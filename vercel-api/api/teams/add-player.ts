import type { VercelRequest, VercelResponse } from "@vercel/node";
import { verifyJWT } from "../../lib/auth";
import { hasuraAdmin } from "../../lib/hasura";
import crypto from "crypto";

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

const CHECK_PLAYER_IN_TOURNAMENT = `
  query CheckPlayerInTournament($tournamentId: uuid!, $userId: uuid!) {
    players(
      where: {
        user_id: { _eq: $userId }
        team: { tournament_id: { _eq: $tournamentId } }
      }
      limit: 1
    ) {
      id
      team {
        id
        name
      }
    }
  }
`;

interface PlayerCheckResult {
  players: Array<{
    id: string;
    team: { id: string; name: string };
  }>;
}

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

const FIND_USER_BY_PHONE = `
  query FindUserByPhone($phone: String!) {
    app_users(where: { mobile_number: { _eq: $phone } }, limit: 1) {
      id
    }
  }
`;

const INSERT_SHADOW_USER = `
  mutation InsertShadowUser($id: uuid!, $phone: String!, $name: String) {
    insert_app_users_one(object: {
      id: $id,
      mobile_number: $phone,
      name: $name,
      is_shadow: true
    }) {
      id
    }
  }
`;

const INSERT_PLAYER = `
  mutation InsertPlayer(
    $teamId: uuid!,
    $userId: uuid!,
    $name: String!,
    $jerseyNumber: smallint
  ) {
    insert_players_one(object: {
      team_id: $teamId,
      user_id: $userId,
      name: $name,
      jersey_number: $jerseyNumber
    }) {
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

interface FindUserResult {
  app_users: Array<{ id: string }>;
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

    const { teamId, phone, name, jerseyNumber } = req.body as {
      teamId?: string;
      phone?: string;
      name?: string;
      jerseyNumber?: number;
    };

    if (!teamId || !phone) {
      res.status(400).json({ error: "teamId and phone are required" });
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

    // 3. Find user by phone; if not found, create shadow
    let playerId: string;
    const { app_users } = await hasuraAdmin.query<FindUserResult>(
      FIND_USER_BY_PHONE,
      { phone }
    );

    if (app_users.length > 0) {
      playerId = app_users[0].id;
    } else {
      playerId = crypto.randomUUID();
      await hasuraAdmin.mutate(INSERT_SHADOW_USER, {
        id: playerId,
        phone,
        name: name ?? null,
      });
    }

    // 4. Check if player already exists in this tournament
    const existingCheck = await hasuraAdmin.query<PlayerCheckResult>(
      CHECK_PLAYER_IN_TOURNAMENT,
      { tournamentId: team.tournament_id, userId: playerId }
    );

    if (existingCheck.players.length > 0) {
      const existingTeam = existingCheck.players[0].team;
      if (existingTeam.id === teamId) {
        res.status(409).json({ error: "Already in this team" });
      } else {
        res.status(409).json({ error: `Already in team "${existingTeam.name}"` });
      }
      return;
    }

    // 5. Insert player record (handle duplicate)
    try {
      const result = await hasuraAdmin.mutate<{
        insert_players_one: { id: string };
      }>(INSERT_PLAYER, {
        teamId,
        userId: playerId,
        name: name || "Unknown",
        jerseyNumber: jerseyNumber ?? null,
      });

      res.status(200).json({ playerId: result.insert_players_one.id });
    } catch (insertError: unknown) {
      const msg = insertError instanceof Error ? insertError.message : "";
      if (msg.includes("Uniqueness violation") || msg.includes("unique") || msg.includes("duplicate")) {
        res.status(409).json({ error: "This player is already in the team" });
      } else {
        throw insertError;
      }
    }
  } catch (error: unknown) {
    const message =
      error instanceof Error ? error.message : "Internal server error";
    console.error("teams/add-player error:", error);
    res.status(500).json({ error: message });
  }
}
