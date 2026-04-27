import type { VercelRequest, VercelResponse } from "@vercel/node";
import { verifyJWT } from "../../lib/auth";
import { hasuraAdmin } from "../../lib/hasura";
import crypto from "crypto";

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

const INSERT_TOURNAMENT_ADMIN = `
  mutation InsertTournamentAdmin($tournamentId: uuid!, $userId: uuid!) {
    insert_tournament_admins_one(object: {
      tournament_id: $tournamentId,
      user_id: $userId
    }) {
      id
    }
  }
`;

interface OwnerResult {
  tournaments_by_pk: { id: string; created_by: string } | null;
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

    const { tournamentId, phone } = req.body as {
      tournamentId?: string;
      phone?: string;
    };

    if (!tournamentId || !phone) {
      res
        .status(400)
        .json({ error: "tournamentId and phone are required" });
      return;
    }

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

    // 2. Find user by phone; if not found, create shadow user
    let targetUserId: string;
    const { app_users } = await hasuraAdmin.query<FindUserResult>(
      FIND_USER_BY_PHONE,
      { phone }
    );

    if (app_users.length > 0) {
      targetUserId = app_users[0].id;
    } else {
      targetUserId = crypto.randomUUID();
      await hasuraAdmin.mutate(INSERT_SHADOW_USER, {
        id: targetUserId,
        phone,
      });
    }

    // 3. Insert tournament admin
    await hasuraAdmin.mutate(INSERT_TOURNAMENT_ADMIN, {
      tournamentId,
      userId: targetUserId,
    });

    res.status(200).json({ success: true });
  } catch (error: unknown) {
    const message =
      error instanceof Error ? error.message : "Internal server error";
    console.error("tournaments/add-admin error:", error);
    res.status(500).json({ error: message });
  }
}
