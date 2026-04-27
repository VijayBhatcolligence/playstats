import type { VercelRequest, VercelResponse } from "@vercel/node";
import { auth as firebaseAuth } from "../../lib/firebase-admin";
import { signJWT } from "../../lib/auth";
import { hasuraAdmin } from "../../lib/hasura";
import crypto from "crypto";

// ---- GraphQL fragments ----

const FIND_USER_BY_EMAIL = `
  query FindUserByEmail($email: String!) {
    app_users(where: { email: { _eq: $email } }, limit: 1) {
      id
      is_shadow
      name
      mobile_number
    }
  }
`;

const FIND_USER_BY_PHONE = `
  query FindUserByPhone($phone: String!) {
    app_users(where: { mobile_number: { _eq: $phone } }, limit: 1) {
      id
      is_shadow
      name
    }
  }
`;

const INSERT_USER = `
  mutation InsertUser($id: uuid!, $email: String!, $phone: String!, $name: String!, $isShadow: Boolean!) {
    insert_app_users_one(object: {
      id: $id,
      email: $email,
      mobile_number: $phone,
      name: $name,
      is_shadow: $isShadow
    }) {
      id
    }
  }
`;

const ACTIVATE_SHADOW_USER = `
  mutation ActivateShadow($id: uuid!, $email: String!, $name: String!) {
    update_app_users_by_pk(
      pk_columns: { id: $id },
      _set: { is_shadow: false, email: $email, name: $name }
    ) {
      id
    }
  }
`;

// ---- Types ----

interface FindUserResult {
  app_users: Array<{
    id: string;
    is_shadow: boolean;
    name: string | null;
    mobile_number: string | null;
  }>;
}

interface InsertUserResult {
  insert_app_users_one: { id: string };
}

// ---- Handler ----

export default async function handler(
  req: VercelRequest,
  res: VercelResponse
): Promise<void> {
  // CORS preflight
  if (req.method === "OPTIONS") {
    res.status(200).end();
    return;
  }

  if (req.method !== "POST") {
    res.status(405).json({ error: "Method not allowed" });
    return;
  }

  try {
    const { firebaseIdToken, name, mobileNumber } = req.body as {
      firebaseIdToken?: string;
      name?: string;
      mobileNumber?: string;
    };

    if (!firebaseIdToken) {
      res.status(400).json({ error: "firebaseIdToken is required" });
      return;
    }

    // 1. Verify Firebase ID token → extract email
    const decoded = await firebaseAuth.verifyIdToken(firebaseIdToken);
    const email = decoded.email;

    if (!email) {
      res.status(400).json({ error: "Firebase token has no email" });
      return;
    }

    // 2. Look up user by email
    const { app_users } = await hasuraAdmin.query<FindUserResult>(
      FIND_USER_BY_EMAIL,
      { email }
    );

    let userId: string;

    if (app_users.length > 0) {
      // ── RETURNING USER ──
      const existing = app_users[0];
      userId = existing.id;

      // If shadow user, activate them
      if (existing.is_shadow) {
        await hasuraAdmin.mutate(ACTIVATE_SHADOW_USER, {
          id: userId,
          email,
          name: name || existing.name || "",
        });
      }
    } else if (mobileNumber) {
      // ── SIGN UP: check if shadow user exists by phone ──
      const phoneResult = await hasuraAdmin.query<FindUserResult>(
        FIND_USER_BY_PHONE,
        { phone: mobileNumber }
      );

      if (phoneResult.app_users.length > 0 && phoneResult.app_users[0].is_shadow) {
        // Shadow user exists by phone → activate
        userId = phoneResult.app_users[0].id;
        await hasuraAdmin.mutate(ACTIVATE_SHADOW_USER, {
          id: userId,
          email,
          name: name || phoneResult.app_users[0].name || "",
        });
      } else if (phoneResult.app_users.length > 0) {
        // Real user with this phone already exists
        res.status(409).json({ error: "A user with this mobile number already exists" });
        return;
      } else {
        // Brand new user
        userId = crypto.randomUUID();
        await hasuraAdmin.mutate<InsertUserResult>(INSERT_USER, {
          id: userId,
          email,
          phone: mobileNumber,
          name: name || "",
          isShadow: false,
        });
      }
    } else {
      // ── SIGN IN but no user found ──
      res.status(404).json({ error: "No account found with this email. Please sign up first." });
      return;
    }

    // 3. Sign custom JWT with Hasura claims
    const { token, expiresAt } = signJWT(userId);

    res.status(200).json({
      accessToken: token,
      userId,
      expiresAt,
    });
  } catch (error: unknown) {
    const message =
      error instanceof Error ? error.message : "Internal server error";
    console.error("auth/exchange error:", error);
    res.status(500).json({ error: message });
  }
}
