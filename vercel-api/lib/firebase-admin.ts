import * as admin from "firebase-admin";

function getFirebaseApp(): admin.app.App {
  // Handle already-initialized case (Vercel cold start reuse)
  if (admin.apps.length > 0) {
    return admin.apps[0]!;
  }

  const serviceAccountJson = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (!serviceAccountJson) {
    throw new Error("FIREBASE_SERVICE_ACCOUNT env var is not set");
  }

  const serviceAccount = JSON.parse(serviceAccountJson);

  return admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
  });
}

const app = getFirebaseApp();

/** Firebase Auth instance for verifying ID tokens */
export const auth = admin.auth(app);

/** Firebase Cloud Messaging instance for sending push notifications */
export const messaging = admin.messaging(app);
