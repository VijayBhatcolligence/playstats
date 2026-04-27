import type { VercelRequest, VercelResponse } from "@vercel/node";
import { verifyJWT } from "../../lib/auth";
import { hasuraAdmin } from "../../lib/hasura";

const INSERT_TOURNAMENT = `
  mutation InsertTournament(
    $name: String!,
    $sportId: uuid!,
    $format: String!,
    $isPublic: Boolean!,
    $startDate: date,
    $endDate: date,
    $createdBy: uuid!,
    $metadata: jsonb!
  ) {
    insert_tournaments_one(object: {
      name: $name,
      sport_id: $sportId,
      format: $format,
      is_public: $isPublic,
      start_date: $startDate,
      end_date: $endDate,
      created_by: $createdBy,
      metadata: $metadata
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

interface InsertTournamentResult {
  insert_tournaments_one: { id: string };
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

    const { name, sportId, format, isPublic, startDate, endDate, metadata } =
      req.body as {
        name?: string;
        sportId?: string;
        format?: string;
        isPublic?: boolean;
        startDate?: string;
        endDate?: string;
        metadata?: Record<string, unknown>;
      };

    if (!name || !sportId || !format) {
      res
        .status(400)
        .json({ error: "name, sportId, and format are required" });
      return;
    }

    // 1. Insert tournament
    const { insert_tournaments_one } =
      await hasuraAdmin.mutate<InsertTournamentResult>(INSERT_TOURNAMENT, {
        name,
        sportId,
        format,
        isPublic: isPublic ?? true,
        startDate: startDate ?? null,
        endDate: endDate ?? null,
        createdBy: userId,
        metadata: metadata ?? {},
      });

    const tournamentId = insert_tournaments_one.id;

    // 2. Add creator as first admin
    await hasuraAdmin.mutate(INSERT_TOURNAMENT_ADMIN, {
      tournamentId,
      userId,
    });

    res.status(200).json({ tournamentId });
  } catch (error: unknown) {
    const message =
      error instanceof Error ? error.message : "Internal server error";
    console.error("tournaments/create error:", error);
    res.status(500).json({ error: message });
  }
}
