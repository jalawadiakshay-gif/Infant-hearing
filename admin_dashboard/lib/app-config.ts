/**
 * "Please update" settings for the mobile app, stored in Firestore
 * `config/app` and read by the app (see infant_hearing_app/lib/core/update).
 *
 * Builds are compared, not version names: the build is the number after the
 * "+" of `version:` in the app's pubspec.yaml (1.0.2+3 → build 3). The app
 * shows its version and build at the bottom of the Profile tab.
 */

export interface AppConfig {
  /** Newest build available to testers. Older builds see "a new version is available". */
  latestBuild: number;
  /** Its version name, shown to users ("1.0.3"). */
  latestVersion: string;
  /** Builds below this one stop and show "please update". Null = none. */
  minBuild: number | null;
  /** https link where the new version can be installed. */
  downloadUrl: string | null;
  /** Optional note shown on the "please update" page. */
  message: string | null;
}

export interface StoredAppConfig extends AppConfig {
  updatedAt: string | null;
  updatedBy: string | null;
}

export const MAX_BUILD = 100000;
const VERSION_RE = /^\d{1,3}(\.\d{1,3}){1,3}$/;

const int = (v: unknown): number | null => {
  const n = typeof v === "string" && v.trim() !== "" ? Number(v) : v;
  return typeof n === "number" && Number.isInteger(n) ? n : null;
};

/** Validates the settings form; returns the clean settings or a message for the person. */
export function parseAppConfig(body: unknown): { config: AppConfig } | { error: string } {
  const b = (body ?? {}) as Record<string, unknown>;
  const latestBuild = int(b.latestBuild);
  if (latestBuild == null || latestBuild < 1 || latestBuild > MAX_BUILD) {
    return { error: "Enter the newest build number (a whole number, e.g. 4)" };
  }
  const latestVersion = typeof b.latestVersion === "string" ? b.latestVersion.trim() : "";
  if (!VERSION_RE.test(latestVersion)) return { error: "Enter the newest version name, e.g. 1.0.3" };

  let minBuild: number | null = null;
  if (b.minBuild !== null && b.minBuild !== undefined && b.minBuild !== "") {
    minBuild = int(b.minBuild);
    if (minBuild == null || minBuild < 1) return { error: "The oldest allowed build must be a whole number" };
    if (minBuild > latestBuild) {
      return { error: "The oldest allowed build cannot be newer than the newest build — every phone would be locked" };
    }
  }

  let downloadUrl: string | null = null;
  if (typeof b.downloadUrl === "string" && b.downloadUrl.trim() !== "") {
    const raw = b.downloadUrl.trim();
    let url: URL | null = null;
    try {
      url = new URL(raw);
    } catch {
      url = null;
    }
    if (!url || url.protocol !== "https:" || raw.length > 500) {
      return { error: "The download link must be a web address starting with https://" };
    }
    downloadUrl = raw;
  }
  if (minBuild != null && downloadUrl == null) {
    return { error: "Add a download link: phones below the oldest allowed build can only install the update from it" };
  }

  const message = typeof b.message === "string" && b.message.trim() !== "" ? b.message.trim() : null;
  if (message && message.length > 300) return { error: "Keep the note under 300 characters" };

  return { config: { latestBuild, latestVersion, minBuild, downloadUrl, message } };
}

/** What a phone with `build` will show. */
export function promptFor(config: Pick<AppConfig, "latestBuild" | "minBuild">, build: number): "none" | "optional" | "required" {
  if (config.minBuild != null && build < config.minBuild) return "required";
  if (build < config.latestBuild) return "optional";
  return "none";
}
