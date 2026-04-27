import jwt from "jsonwebtoken";

const JWT_SECRET = process.env.NHOST_JWT_SECRET || "";

interface HasuraClaims {
  "x-hasura-user-id": string;
  "x-hasura-default-role": string;
  "x-hasura-allowed-roles": string[];
}

interface JwtPayload {
  sub: string;
  iat: number;
  exp: number;
  "https://hasura.io/jwt/claims": HasuraClaims;
}

/**
 * Verify a Bearer JWT from the Authorization header.
 * Returns the userId (sub claim) or null if invalid/missing.
 */
export async function verifyJWT(
  authHeader?: string
): Promise<string | null> {
  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return null;
  }

  const token = authHeader.slice(7);

  try {
    const decoded = jwt.verify(token, JWT_SECRET, {
      algorithms: ["HS256"],
    }) as JwtPayload;

    return decoded.sub || null;
  } catch {
    return null;
  }
}

/**
 * Sign a new HS256 JWT with Hasura claims.
 * Token expires in 15 minutes.
 */
export function signJWT(
  userId: string
): { token: string; expiresAt: number } {
  const now = Math.floor(Date.now() / 1000);
  const exp = now + 15 * 60; // 15 minutes

  const payload: JwtPayload = {
    sub: userId,
    iat: now,
    exp,
    "https://hasura.io/jwt/claims": {
      "x-hasura-user-id": userId,
      "x-hasura-default-role": "user",
      "x-hasura-allowed-roles": ["user"],
    },
  };

  const token = jwt.sign(payload, JWT_SECRET, { algorithm: "HS256" });

  return { token, expiresAt: exp };
}
