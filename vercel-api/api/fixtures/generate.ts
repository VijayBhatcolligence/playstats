import type { VercelRequest, VercelResponse } from "@vercel/node";
import { verifyJWT } from "../../lib/auth";
import { hasuraAdmin } from "../../lib/hasura";

const CHECK_TOURNAMENT_OWNER = `
  query CheckTournamentOwner($tournamentId: uuid!, $userId: uuid!) {
    tournaments_by_pk(id: $tournamentId) {
      id
      created_by
    }
    tournament_admins(
      where: { tournament_id: { _eq: $tournamentId }, user_id: { _eq: $userId } }
      limit: 1
    ) {
      id
    }
  }
`;

const GET_TEAMS = `
  query GetTeams($tournamentId: uuid!) {
    teams(where: { tournament_id: { _eq: $tournamentId } }, order_by: { created_at: asc }) {
      id
      name
    }
  }
`;

const INSERT_MATCHES = `
  mutation InsertMatches($objects: [matches_insert_input!]!) {
    insert_matches(objects: $objects) {
      affected_rows
    }
  }
`;

interface OwnerResult {
  tournaments_by_pk: { id: string; created_by: string } | null;
  tournament_admins: Array<{ id: string }>;
}

interface TeamsResult {
  teams: Array<{ id: string; name: string }>;
}

interface InsertMatchesResult {
  insert_matches: { affected_rows: number };
}

interface MatchInsert {
  tournament_id: string;
  team_a_id: string;
  team_b_id: string | null;
  round: string;
  match_number: number;
  status: string;
  metadata?: Record<string, unknown>;
}

type Format = "league" | "knockout" | "league_knockout" | "group_knockout";

// Shuffle array in place (Fisher-Yates)
function shuffle<T>(arr: T[]): T[] {
  const a = [...arr];
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

/**
 * Generate round-robin fixtures: every team plays every other team once.
 */
function generateLeague(
  tournamentId: string,
  teams: Array<{ id: string }>,
  stage?: string,
  groupName?: string
): MatchInsert[] {
  const matches: MatchInsert[] = [];
  let matchNum = 1;

  for (let i = 0; i < teams.length; i++) {
    for (let j = i + 1; j < teams.length; j++) {
      const roundLabel = groupName || stage || "League";
      const meta: Record<string, unknown> = {};
      if (stage) meta.stage = stage;
      if (groupName) meta.group_name = groupName;

      matches.push({
        tournament_id: tournamentId,
        team_a_id: teams[i].id,
        team_b_id: teams[j].id,
        round: roundLabel,
        match_number: matchNum++,
        status: "upcoming",
        metadata: meta,
      });
    }
  }

  return matches;
}

/**
 * Generate knockout bracket.
 * If team count is not a power of 2, add byes (team_b_id = null).
 */
function generateKnockout(
  tournamentId: string,
  teams: Array<{ id: string }>,
  stage?: string
): MatchInsert[] {
  const shuffled = shuffle(teams);
  const matches: MatchInsert[] = [];

  // Next power of 2
  let bracketSize = 1;
  while (bracketSize < shuffled.length) bracketSize *= 2;

  // Determine round labels based on bracket size
  const totalFirstRoundMatches = bracketSize / 2;
  const roundLabels: Record<number, string> = {
    2: "Final",
    4: "SF",
    8: "QF",
  };
  const roundLabel =
    roundLabels[totalFirstRoundMatches * 2] ||
    `Round of ${totalFirstRoundMatches * 2}`;

  let matchNum = 1;

  for (let i = 0; i < bracketSize; i += 2) {
    const teamA = shuffled[i] || null;
    const teamB = shuffled[i + 1] || null;

    if (!teamA) continue;

    const meta: Record<string, unknown> = {};
    if (stage) meta.stage = stage;

    matches.push({
      tournament_id: tournamentId,
      team_a_id: teamA.id,
      team_b_id: teamB ? teamB.id : null,
      round: roundLabel,
      match_number: matchNum++,
      status: teamB ? "upcoming" : "upcoming",
      metadata: meta,
    });
  }

  return matches;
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

    const { tournamentId, mode, format, options, matches } = req.body as {
      tournamentId?: string;
      mode?: "auto" | "manual";
      format?: Format;
      options?: { groupCount?: number; advanceCount?: number };
      matches?: Array<{
        teamAId: string;
        teamBId: string;
        round?: string;
        matchNumber?: number;
        scheduledAt?: string;
        venue?: string;
      }>;
    };

    if (!tournamentId) {
      res.status(400).json({ error: "tournamentId is required" });
      return;
    }

    const effectiveMode = mode || "auto";

    // 1. Check ownership/admin
    const ownerData = await hasuraAdmin.query<OwnerResult>(
      CHECK_TOURNAMENT_OWNER,
      { tournamentId, userId }
    );

    const tournament = ownerData.tournaments_by_pk;
    if (!tournament) {
      res.status(404).json({ error: "Tournament not found" });
      return;
    }

    const isAdmin =
      tournament.created_by === userId ||
      ownerData.tournament_admins.length > 0;

    if (!isAdmin) {
      res.status(403).json({ error: "Not authorized for this tournament" });
      return;
    }

    let allMatches: MatchInsert[] = [];

    if (effectiveMode === "manual") {
      // Manual mode: accept matches array directly
      if (!matches || matches.length === 0) {
        res
          .status(400)
          .json({ error: "matches array is required for manual mode" });
        return;
      }

      allMatches = matches.map((m, idx) => ({
        tournament_id: tournamentId,
        team_a_id: m.teamAId,
        team_b_id: m.teamBId,
        round: m.round || "Round 1",
        match_number: m.matchNumber ?? idx + 1,
        status: "upcoming",
        ...(m.scheduledAt || m.venue
          ? {
              metadata: {
                ...(m.scheduledAt ? { scheduled_at: m.scheduledAt } : {}),
                ...(m.venue ? { venue: m.venue } : {}),
              },
            }
          : {}),
      }));
    } else {
      // Auto mode: generate fixtures from format
      if (!format) {
        res
          .status(400)
          .json({ error: "format is required for auto mode" });
        return;
      }

      const validFormats: Format[] = [
        "league",
        "knockout",
        "league_knockout",
        "group_knockout",
      ];
      if (!validFormats.includes(format)) {
        res.status(400).json({
          error: `Invalid format. Must be one of: ${validFormats.join(", ")}`,
        });
        return;
      }

      // 2. Fetch all teams
      const { teams } = await hasuraAdmin.query<TeamsResult>(GET_TEAMS, {
        tournamentId,
      });

      if (teams.length < 2) {
        res
          .status(400)
          .json({ error: "Need at least 2 teams to generate fixtures" });
        return;
      }

      // 3. Generate fixtures based on format
      switch (format) {
        case "league": {
          allMatches = generateLeague(tournamentId, teams);
          break;
        }

        case "knockout": {
          allMatches = generateKnockout(tournamentId, teams);
          break;
        }

        case "league_knockout": {
          // League phase first, then top N advance to knockout
          // Knockout matches will be generated later when league phase completes
          allMatches = generateLeague(tournamentId, teams, "league");
          break;
        }

        case "group_knockout": {
          const groupCount = options?.groupCount || 2;
          const shuffled = shuffle(teams);

          // Split into groups
          const groups: Array<{ id: string }[]> = Array.from(
            { length: groupCount },
            () => []
          );

          shuffled.forEach((team, idx) => {
            groups[idx % groupCount].push(team);
          });

          // Generate round-robin for each group
          const groupLabels = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
          for (let g = 0; g < groups.length; g++) {
            const groupName = `Group ${groupLabels[g] || g + 1}`;
            const groupMatches = generateLeague(
              tournamentId,
              groups[g],
              "group",
              groupName
            );
            allMatches.push(...groupMatches);
          }
          break;
        }
      }
    }

    if (allMatches.length === 0) {
      res.status(400).json({ error: "No matches could be generated" });
      return;
    }

    // 4. Bulk insert matches
    const result = await hasuraAdmin.mutate<InsertMatchesResult>(
      INSERT_MATCHES,
      { objects: allMatches }
    );

    res.status(200).json({
      success: true,
      matchesCreated: result.insert_matches.affected_rows,
    });
  } catch (error: unknown) {
    const message =
      error instanceof Error ? error.message : "Internal server error";
    console.error("fixtures/generate error:", error);
    res.status(500).json({ error: message });
  }
}
