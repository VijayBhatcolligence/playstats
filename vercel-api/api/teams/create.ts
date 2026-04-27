import type { VercelRequest, VercelResponse } from "@vercel/node";
import { verifyJWT } from "../../lib/auth";
import { hasuraAdmin } from "../../lib/hasura";
import crypto from "crypto";

const CHECK_TOURNAMENT_ADMIN = `
  query CheckTournamentAdmin($tournamentId: uuid!, $userId: uuid!) {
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

const FIND_USER_BY_PHONE = `
  query FindUserByPhone($phone: String!) {
    app_users(where: { mobile_number: { _eq: $phone } }, limit: 1) {
      id
    }
  }
`;

const INSERT_SHADOW_USER = `
  mutation InsertShadowUser($id: uuid!, $phone: String!) {
    insert_app_users_one(object: {
      id: $id,
      mobile_number: $phone,
      is_shadow: true
    }) {
      id
    }
  }
`;

const INSERT_TEAM = `
  mutation InsertTeam(
    $tournamentId: uuid!,
    $name: String!,
    $captainUserId: uuid,
    $metadata: jsonb
  ) {
    insert_teams_one(object: {
      tournament_id: $tournamentId,
      name: $name,
      captain_user_id: $captainUserId,
      metadata: $metadata
    }) {
      id
    }
  }
`;

interface CheckAdminResult {
  tournaments_by_pk: { id: string; created_by: string } | null;
  tournament_admins: Array<{ id: string }>;
}

interface FindUserResult {
  app_users: Array<{ id: string }>;
}

interface InsertResult {
  insert_app_users_one?: { id: string };
  insert_teams_one?: { id: string };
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

    const { tournamentId, name, captainPhone, logoUrl } = req.body as {
      tournamentId?: string;
      name?: string;
      captainPhone?: string;
      logoUrl?: string;
    };

    if (!tournamentId || !name) {
      res.status(400).json({ error: "tournamentId and name are required" });
      return;
    }

    // 1. Check admin/ownership
    const adminCheck = await hasuraAdmin.query<CheckAdminResult>(
      CHECK_TOURNAMENT_ADMIN,
      { tournamentId, userId }
    );

    const tournament = adminCheck.tournaments_by_pk;
    if (!tournament) {
      res.status(404).json({ error: "Tournament not found" });
      return;
    }

    const isAdmin =
      tournament.created_by === userId ||
      adminCheck.tournament_admins.length > 0;

    if (!isAdmin) {
      res.status(403).json({ error: "Not authorized for this tournament" });
      return;
    }

    // 2. If captainPhone provided, find or create shadow user
    let captainId: string | null = null;
    if (captainPhone) {
      const { app_users } = await hasuraAdmin.query<FindUserResult>(
        FIND_USER_BY_PHONE,
        { phone: captainPhone }
      );

      if (app_users.length > 0) {
        captainId = app_users[0].id;
      } else {
        captainId = crypto.randomUUID();
        await hasuraAdmin.mutate<InsertResult>(INSERT_SHADOW_USER, {
          id: captainId,
          phone: captainPhone,
        });
      }
    }

    // 3. Build metadata with logo if provided
    const teamMetadata: Record<string, unknown> = {};
    if (logoUrl) {
      teamMetadata.logo_url = logoUrl;
    }

    // 4. Insert team
    const result = await hasuraAdmin.mutate<{
      insert_teams_one: { id: string };
    }>(INSERT_TEAM, {
      tournamentId,
      name,
      captainUserId: captainId,
      metadata: Object.keys(teamMetadata).length > 0 ? teamMetadata : {},
    });

    res.status(200).json({ teamId: result.insert_teams_one.id });
  } catch (error: unknown) {
    const message =
      error instanceof Error ? error.message : "Internal server error";
    console.error("teams/create error:", error);
    res.status(500).json({ error: message });
  }
}
