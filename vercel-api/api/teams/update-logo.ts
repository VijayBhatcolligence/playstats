import type { VercelRequest, VercelResponse } from "@vercel/node";
import { verifyJWT } from "../../lib/auth";
import { hasuraAdmin } from "../../lib/hasura";

const GET_TEAM_TOURNAMENT = `
  query GetTeamTournament($teamId: uuid!) {
    teams_by_pk(id: $teamId) {
      id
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

const UPDATE_TEAM_LOGO = `
  mutation UpdateTeamLogo($teamId: uuid!, $logoUrl: String!) {
    update_teams_by_pk(
      pk_columns: { id: $teamId },
      _append: { metadata: { logo_url: $logoUrl } }
    ) {
      id
    }
  }
`;

interface TeamResult {
  teams_by_pk: {
    id: string;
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

    const { teamId, logoUrl } = req.body as {
      teamId?: string;
      logoUrl?: string;
    };

    if (!teamId || !logoUrl) {
      res.status(400).json({ error: "teamId and logoUrl are required" });
      return;
    }

    // 1. Get team and its tournament
    const teamData = await hasuraAdmin.query<TeamResult>(
      GET_TEAM_TOURNAMENT,
      { teamId }
    );

    const team = teamData.teams_by_pk;
    if (!team) {
      res.status(404).json({ error: "Team not found" });
      return;
    }

    // 2. Check admin authorization
    const isCreator = team.tournament.created_by === userId;
    let isAdmin = isCreator;

    if (!isAdmin) {
      const adminCheck = await hasuraAdmin.query<AdminResult>(
        CHECK_TOURNAMENT_ADMIN,
        { tournamentId: team.tournament_id, userId }
      );
      isAdmin = adminCheck.tournament_admins.length > 0;
    }

    if (!isAdmin) {
      res.status(403).json({ error: "Not authorized for this tournament" });
      return;
    }

    // 3. Update team logo in metadata
    await hasuraAdmin.mutate(UPDATE_TEAM_LOGO, { teamId, logoUrl });

    res.status(200).json({ success: true });
  } catch (error: unknown) {
    const message =
      error instanceof Error ? error.message : "Internal server error";
    console.error("teams/update-logo error:", error);
    res.status(500).json({ error: message });
  }
}
