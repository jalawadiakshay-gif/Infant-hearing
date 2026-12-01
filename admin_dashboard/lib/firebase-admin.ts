import { initializeApp, getApps, cert, App } from "firebase-admin/app";
import { getFirestore, Firestore } from "firebase-admin/firestore";
import { getAuth, Auth } from "firebase-admin/auth";
import { getStorage } from "firebase-admin/storage";

/** The Storage bucket the app writes screening reports and videos to. */
function bucketName(): string {
  return (
    process.env.FIREBASE_STORAGE_BUCKET ||
    process.env.NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET ||
    `${process.env.FIREBASE_PROJECT_ID ?? ""}.firebasestorage.app`
  );
}

// ── Lazy initialization — only runs when first called, not at import time ──
function getAdminApp(): App {
  if (getApps().length > 0) return getApps()[0]!;

  return initializeApp({
    credential: cert({
      projectId: process.env.FIREBASE_PROJECT_ID ?? "",
      clientEmail: process.env.FIREBASE_CLIENT_EMAIL ?? "",
      privateKey: (process.env.FIREBASE_PRIVATE_KEY ?? "").replace(/\\n/g, "\n"),
    }),
    storageBucket: bucketName(),
  });
}

export function getDb(): Firestore {
  return getFirestore(getAdminApp());
}

export function getAdminAuth(): Auth {
  return getAuth(getAdminApp());
}

/** Default Storage bucket (screenings/{id}/report.pdf, screenings/{id}/video.mp4). */
export function getBucket() {
  return getStorage(getAdminApp()).bucket();
}

// Convenience re-export for API routes
export const db = new Proxy({} as Firestore, {
  get(_target, prop) {
    const firestoreInstance = getDb();
    const value = (firestoreInstance as unknown as Record<string | symbol, unknown>)[prop];
    if (typeof value === "function") return value.bind(firestoreInstance);
    return value;
  },
});
