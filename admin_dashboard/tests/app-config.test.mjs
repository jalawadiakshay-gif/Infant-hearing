// "Please update" settings for the mobile app.
//   npm test
import assert from "node:assert/strict";
import { test } from "node:test";
import { parseAppConfig, promptFor } from "../lib/app-config.ts";

const ok = { latestBuild: "4", latestVersion: "1.0.3", minBuild: "", downloadUrl: "https://example.org/app", message: "" };

test("a normal update: newest version only", () => {
  assert.deepEqual(parseAppConfig(ok), {
    config: { latestBuild: 4, latestVersion: "1.0.3", minBuild: null, downloadUrl: "https://example.org/app", message: null },
  });
  assert.deepEqual(parseAppConfig({ ...ok, downloadUrl: "" }).config.downloadUrl, null, "link optional without a minimum");
});

test("numbers may come as numbers or digits; notes are trimmed", () => {
  const r = parseAppConfig({ ...ok, latestBuild: 7, minBuild: 5, message: "  Fixes the BOA test  " });
  assert.equal(r.config.latestBuild, 7);
  assert.equal(r.config.minBuild, 5);
  assert.equal(r.config.message, "Fixes the BOA test");
});

test("settings that could lock every phone or confuse users are refused", () => {
  for (const [why, body] of [
    ["no build", { ...ok, latestBuild: "" }],
    ["build not whole", { ...ok, latestBuild: "4.5" }],
    ["build zero", { ...ok, latestBuild: 0 }],
    ["bad version name", { ...ok, latestVersion: "v1" }],
    ["minimum above newest", { ...ok, minBuild: "5" }],
    ["minimum not whole", { ...ok, minBuild: "x" }],
    ["minimum without link", { ...ok, minBuild: "3", downloadUrl: "" }],
    ["http link", { ...ok, downloadUrl: "http://example.org" }],
    ["not a link", { ...ok, downloadUrl: "example.org" }],
    ["javascript link", { ...ok, downloadUrl: "javascript:alert(1)" }],
    ["long note", { ...ok, message: "x".repeat(301) }],
  ]) {
    assert.ok("error" in parseAppConfig(body), why);
  }
});

test("what each installed build shows", () => {
  const c = { latestBuild: 5, minBuild: 3 };
  assert.equal(promptFor(c, 2), "required");
  assert.equal(promptFor(c, 3), "optional");
  assert.equal(promptFor(c, 4), "optional");
  assert.equal(promptFor(c, 5), "none");
  assert.equal(promptFor(c, 6), "none", "a newer test build is never told to update");
  assert.equal(promptFor({ latestBuild: 5, minBuild: null }, 1), "optional");
});
