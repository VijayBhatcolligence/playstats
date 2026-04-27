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

const UPSERT_MATCH_SCORE_RESULT = `
  mutation UpsertMatchScoreResult(
    $matchId: uuid!,
    $result: String!
  ) {
    insert_match_scores_one(
      object: {
        match_id: $matchId,
        innings_or_set: 0,
        result: $result,
        is_current: true
      },
      on_conflict: {
        constraint: match_scores_match_id_innings_or_set_key,
        update_columns: [result, updated_at]
      }
    ) {
      id
    }
  }
`;

const COMPLETE_MATCH = `
  mutation CompleteMatch($matchId: uuid!, $winnerTeamId: uuid!) {
    update_matches_by_pk(
      pk_columns: { id: $matchId },
      _set: { status: "completed", winner_team_id: $winnerTeamId }
    ) {
      id
      tournament_id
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

interface CompleteMatchResult {
  update_matches_by_pk: { id: string; tournament_id: string };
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

    const { matchId, winnerTeamId, resultDescription } = req.body as {
      matchId?: string;
      winnerTeamId?: string;
      resultDescription?: string;
    };

    if (!matchId || !winnerTeamId) {
      res
        .status(400)
        .json({ error: "matchId and winnerTeamId are required" });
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

    // 3. Upsert match_scores with result description
    if (resultDescription) {
      await hasuraAdmin.mutate(UPSERT_MATCH_SCORE_RESULT, {
        matchId,
        result: resultDescription,
      });
    }

    // 4. Update match as completed with winner
    await hasuraAdmin.mutate<CompleteMatchResult>(COMPLETE_MATCH, {
      matchId,
      winnerTeamId,
    });

    // 5. Fire-and-forget notification (internal call)
    try {
      const baseUrl = process.env.VERCEL_URL
        ? `https://${process.env.VERCEL_URL}`
        : "http://localhost:3000";

      fetch(`${baseUrl}/api/notifications/send`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-internal-secret": process.env.INTERNAL_API_SECRET || "",
        },
        body: JSON.stringify({
          tournamentId: match.tournament_id,
          title: "Match Completed",
          body: resultDescription || "A match has been completed",
          data: { matchId, winnerTeamId },
        }),
      }).catch(() => {
        // Intentionally swallowed — fire-and-forget
      });
    } catch {
      // Intentionally swallowed — fire-and-forget
    }

    res.status(200).json({ success: true });
  } catch (error: unknown) {
    const message =
      error instanceof Error ? error.message : "Internal server error";
    console.error("matches/complete error:", error);
    res.status(500).json({ error: message });
  }
}
