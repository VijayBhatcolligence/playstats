import type { VercelRequest, VercelResponse } from "@vercel/node";
import { verifyJWT } from "../../lib/auth";
import { hasuraAdmin } from "../../lib/hasura";

const GET_MATCH_TOURNAMENT = `
  query GetMatchTournament($matchId: uuid!) {
    matches_by_pk(id: $matchId) {
      id
      status
      tournament_id
      tournament {
        id
        created_by
      }
    }
  }
`;

const CHECK_TOURNAMENT_ADMIN = `
  query CheckTournamentAdmin($tournamentId: uuid!, $userId: uuid!) {
    tournament_admins(
      where: { tournament_id: { _eq: $tournamentId }, user_id: { _eq: $userId } }
      limit: 1
    ) {
      id
    }
  }
`;

const UPDATE_MATCH_STATUS = `
  mutation UpdateMatchStatus($matchId: uuid!, $status: String!) {
    update_matches_by_pk(
      pk_columns: { id: $matchId },
      _set: { status: $status }
    ) {
      id
    }
  }
`;

const UPSERT_MATCH_SCORE = `
  mutation UpsertMatchScore(
    $matchId: uuid!,
    $inningsOrSet: smallint!,
    $teamAScore: String,
    $teamBScore: String,
    $liveNote: String
  ) {
    insert_match_scores_one(
      object: {
        match_id: $matchId,
        innings_or_set: $inningsOrSet,
        team_a_score: $teamAScore,
        team_b_score: $teamBScore,
        live_note: $liveNote,
        is_current: true
      },
      on_conflict: {
        constraint: match_scores_match_id_innings_or_set_key,
        update_columns: [team_a_score, team_b_score, live_note, updated_at]
      }
    ) {
      id
    }
  }
`;

interface MatchResult {
  matches_by_pk: {
    id: string;
    status: string;
    tournament_id: string;
    tournament: { id: string; created_by: string };
  } | null;
}

interface AdminResult {
  tournament_admins: Array<{ id: string }>;
}

export default async function handler(
  req: VercelRequest,
  res: VercelResponse
): Promise<void> {
  if (req.method === "OPTIONS") {
    res.status(200).end();
    return;
  }

  if (req.method !== "POST") {
    res.status(405).json({ error: "Method not allowed" });
    return;
  }

  try {
    const userId = await verifyJWT(req.headers.authorization);
    if (!userId) {
      res.status(401).json({ error: "Unauthorized" });
      return;
    }

    const { matchId, inningsOrSet, teamAScore, teamBScore, liveNote } =
      req.body as {
        matchId?: string;
        inningsOrSet?: number;
        teamAScore?: string;
        teamBScore?: string;
        liveNote?: string;
      };

    if (!matchId || inningsOrSet === undefined) {
      res.status(400).json({
        error: "matchId and inningsOrSet are required",
      });
      return;
    }

    // 1. Get match and tournament info
    const matchData = await hasuraAdmin.query<MatchResult>(
      GET_MATCH_TOURNAMENT,
      { matchId }
    );

    const match = matchData.matches_by_pk;
    if (!match) {
      res.status(404).json({ error: "Match not found" });
      return;
    }

    // 2. Check admin authorization
    const isCreator = match.tournament.created_by === userId;
    let isAdmin = isCreator;

    if (!isAdmin) {
      const adminCheck = await hasuraAdmin.query<AdminResult>(
        CHECK_TOURNAMENT_ADMIN,
        { tournamentId: match.tournament_id, userId }
      );
      isAdmin = adminCheck.tournament_admins.length > 0;
    }

    if (!isAdmin) {
      res.status(403).json({ error: "Not authorized for this tournament" });
      return;
    }

    // 3. If match is 'upcoming', transition to 'live'
    if (match.status === "upcoming") {
      await hasuraAdmin.mutate(UPDATE_MATCH_STATUS, {
        matchId,
        status: "live",
      });
    }

    // 4. Upsert match score
    await hasuraAdmin.mutate(UPSERT_MATCH_SCORE, {
      matchId,
      inningsOrSet,
      teamAScore: teamAScore ?? null,
      teamBScore: teamBScore ?? null,
      liveNote: liveNote ?? null,
    });

    res.status(200).json({ success: true });
  } catch (error: unknown) {
    const message =
      error instanceof Error ? error.message : "Internal server error";
    console.error("scores/save error:", error);
    res.status(500).json({ error: message });
  }
}
