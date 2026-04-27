import type { VercelRequest, VercelResponse } from "@vercel/node";
import { messaging } from "../../lib/firebase-admin";
import { hasuraAdmin } from "../../lib/hasura";

const GET_FOLLOWERS_DEVICES = `
  query GetFollowersDevices($tournamentId: uuid!) {
    tournament_followers(where: { tournament_id: { _eq: $tournamentId } }) {
      user_id
      user {
        devices {
          fcm_token
        }
      }
    }
  }
`;

const INSERT_NOTIFICATIONS = `
  mutation InsertNotifications($objects: [notifications_insert_input!]!) {
    insert_notifications(objects: $objects) {
      affected_rows
    }
  }
`;

interface FollowerDevice {
  user_id: string;
  user: {
    devices: Array<{ fcm_token: string }>;
  };
}

interface FollowersResult {
  tournament_followers: FollowerDevice[];
}

interface InsertNotificationsResult {
  insert_notifications: { affected_rows: number };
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
    // 1. Verify internal secret (NOT JWT — internal only)
    const internalSecret = req.headers["x-internal-secret"] as
      | string
      | undefined;
    const expectedSecret = process.env.INTERNAL_API_SECRET;

    if (!expectedSecret || internalSecret !== expectedSecret) {
      res.status(401).json({ error: "Unauthorized: invalid internal secret" });
      return;
    }

    const { tournamentId, title, body, data } = req.body as {
      tournamentId?: string;
      title?: string;
      body?: string;
      data?: Record<string, string>;
    };

    if (!tournamentId || !title || !body) {
      res
        .status(400)
        .json({ error: "tournamentId, title, and body are required" });
      return;
    }

    // 2. Query devices for all users following this tournament
    const { tournament_followers } =
      await hasuraAdmin.query<FollowersResult>(GET_FOLLOWERS_DEVICES, {
        tournamentId,
      });

    // 3. Collect FCM tokens
    const tokens: string[] = [];
    const recipientUserIds: string[] = [];

    for (const follower of tournament_followers) {
      recipientUserIds.push(follower.user_id);
      for (const device of follower.user.devices) {
        if (device.fcm_token) {
          tokens.push(device.fcm_token);
        }
      }
    }

    // 4. Send push notifications via FCM
    let sentCount = 0;
    if (tokens.length > 0) {
      // sendEachForMulticast supports up to 500 tokens per call
      const batchSize = 500;
      for (let i = 0; i < tokens.length; i += batchSize) {
        const batch = tokens.slice(i, i + batchSize);
        const response = await messaging.sendEachForMulticast({
          tokens: batch,
          notification: { title, body },
          data: data ?? {},
        });
        sentCount += response.successCount;
      }
    }

    // 5. Insert notification records for each recipient
    if (recipientUserIds.length > 0) {
      const notificationObjects = recipientUserIds.map((uid) => ({
        user_id: uid,
        tournament_id: tournamentId,
        title,
        body,
        data: data ?? {},
      }));

      await hasuraAdmin.mutate<InsertNotificationsResult>(
        INSERT_NOTIFICATIONS,
        { objects: notificationObjects }
      );
    }

    res.status(200).json({ success: true, sent: sentCount });
  } catch (error: unknown) {
    const message =
      error instanceof Error ? error.message : "Internal server error";
    console.error("notifications/send error:", error);
    res.status(500).json({ error: message });
  }
}
