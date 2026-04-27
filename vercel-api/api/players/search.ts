import type { VercelRequest, VercelResponse } from "@vercel/node";
import { verifyJWT } from "../../lib/auth";
import { hasuraAdmin } from "../../lib/hasura";

const SEARCH_USERS = `
  query SearchUsers($phone: String!) {
    app_users(where: { mobile_number: { _ilike: $phone } }, limit: 5) {
      id
      name
      mobile_number
      avatar_url
    }
  }
`;

interface SearchUsersResult {
  app_users: Array<{
    id: string;
    name: string | null;
    mobile_number: string | null;
    avatar_url: string | null;
  }>;
}

export default async function handler(
  req: VercelRequest,
  res: VercelResponse
): Promise<void> {
  if (req.method === "OPTIONS") {
    res.status(200).end();
    return;
  }

  if (req.method !== "GET") {
    res.status(405).json({ error: "Method not allowed" });
    return;
  }

  try {
    const userId = await verifyJWT(req.headers.authorization);
    if (!userId) {
      res.status(401).json({ error: "Unauthorized" });
      return;
    }

    const phone = req.query.phone as string | undefined;

    if (!phone || phone.length < 3) {
      res
        .status(400)
        .json({ error: "phone query param required (min 3 characters)" });
      return;
    }

    const { app_users } = await hasuraAdmin.query<SearchUsersResult>(
      SEARCH_USERS,
      { phone: `%${phone}%` }
    );

    res.status(200).json({ users: app_users });
  } catch (error: unknown) {
    const message =
      error instanceof Error ? error.message : "Internal server error";
    console.error("players/search error:", error);
    res.status(500).json({ error: message });
  }
}
