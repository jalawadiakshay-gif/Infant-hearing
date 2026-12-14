"use client";

import { useState } from "react";
import { CheckCircle2, Info, Save, ShieldAlert, Smartphone } from "lucide-react";
import { Button, Card, ErrorNotice, Field, Notice, PageHeader, RefreshButton, inputClass } from "@/components/ui";
import { parseAppConfig, type AppConfig, type StoredAppConfig } from "@/lib/app-config";
import { sendJson, useApi } from "@/lib/use-api";
import { formatDateTime } from "@/lib/utils";

type Form = { latestBuild: string; latestVersion: string; minBuild: string; downloadUrl: string; message: string };

const toForm = (c: StoredAppConfig | null): Form => ({
  latestBuild: c?.latestBuild ? String(c.latestBuild) : "",
  latestVersion: c?.latestVersion ?? "",
  minBuild: c?.minBuild ? String(c.minBuild) : "",
  downloadUrl: c?.downloadUrl ?? "",
  message: c?.message ?? "",
});

/** Settings for the "please update" prompt in the mobile app. */
export default function AppUpdatesPage() {
  const { data, error, loading, reload } = useApi<{ config: StoredAppConfig | null }>("/api/app-config");
  return (
    <>
      <PageHeader
        title="App updates"
        subtitle="Tell phones with an older version of the Baalshravya app to install the new one."
        actions={<RefreshButton onClick={reload} loading={loading} />}
      />
      {error && (
        <div className="mb-4">
          <ErrorNotice message={error} onRetry={reload} />
        </div>
      )}
      {loading && !data ? (
        <div className="h-96 animate-pulse rounded-xl border border-line bg-white" />
      ) : data ? (
        // Remounted after each save / refresh so the form shows what is stored.
        <SettingsForm key={data.config?.updatedAt ?? "new"} config={data.config} onSaved={reload} />
      ) : null}
    </>
  );
}

function SettingsForm({ config, onSaved }: { config: StoredAppConfig | null; onSaved: () => void }) {
  const [form, setForm] = useState<Form>(() => toForm(config));
  const [saving, setSaving] = useState(false);
  const [saveError, setSaveError] = useState<string | null>(null);
  const [saved, setSaved] = useState(false);

  const set = (k: keyof Form) => (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement>) => {
    setForm((f) => ({ ...f, [k]: e.target.value }));
    setSaved(false);
  };
  const check = parseAppConfig(form);
  const preview = "config" in check ? check.config : null;

  const save = async () => {
    setSaving(true);
    setSaveError(null);
    try {
      await sendJson("/api/app-config", "POST", form);
      setSaved(true);
      onSaved();
    } catch (e) {
      setSaveError(e instanceof Error ? e.message : "Could not save");
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="grid grid-cols-1 gap-6 xl:grid-cols-3">
      <Card className="xl:col-span-2" title="Versions" subtitle="Phones check these settings every time the app is open.">
        <div className="space-y-5">
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
            <Field label="Newest version name" hint="As shown to users, e.g. 1.0.3">
              <input className={inputClass} value={form.latestVersion} onChange={set("latestVersion")} placeholder="1.0.3" />
            </Field>
            <Field label="Newest build number" hint="The number after + in the app version (1.0.3+4 → 4)">
              <input className={inputClass} inputMode="numeric" value={form.latestBuild} onChange={set("latestBuild")} placeholder="4" />
            </Field>
          </div>
          <Field
            label="Download link"
            hint="Where testers install the new version, e.g. https://appdistribution.firebase.google.com/testerapps"
          >
            <input className={inputClass} value={form.downloadUrl} onChange={set("downloadUrl")} placeholder="https://" />
          </Field>
          <Field
            label="Oldest build that may still be used (optional)"
            hint="Leave empty normally. Phones with an older build stop working until they update."
          >
            <input className={inputClass} inputMode="numeric" value={form.minBuild} onChange={set("minBuild")} placeholder="—" />
          </Field>
          {form.minBuild.trim() !== "" && (
            <Notice tone="refer" icon={ShieldAlert}>
              Use this only when older versions must stop — for example when they would save wrong results. Those phones
              show nothing but the &ldquo;please update&rdquo; page, also without internet, until the new version is installed.
            </Notice>
          )}
          <Field label="Note on the update page (optional)" hint="Shown as written, in every language. At most 300 characters.">
            <textarea
              className={`${inputClass} h-24 py-2`}
              maxLength={300}
              value={form.message}
              onChange={set("message")}
              placeholder="This version fixes the BOA test on some phones."
            />
          </Field>
          {saveError && <ErrorNotice message={saveError} />}
          {saved && (
            <Notice tone="pass" icon={CheckCircle2}>
              Saved. Phones with the app open see the change within a few seconds.
            </Notice>
          )}
          <div className="flex flex-wrap items-center justify-between gap-3">
            <p className="text-xs text-slate-500">
              {config?.updatedAt
                ? `Last saved ${formatDateTime(config.updatedAt)}${config.updatedBy ? ` by ${config.updatedBy}` : ""}.`
                : "Not set yet: no phone is asked to update."}
            </p>
            <Button variant="primary" icon={Save} loading={saving} disabled={!preview} onClick={save}>
              Save
            </Button>
          </div>
          {!preview && "error" in check && (form.latestBuild || form.latestVersion) && (
            <p className="text-sm text-amber-800">{check.error}</p>
          )}
        </div>
      </Card>

      <Card title="What phones will show" subtitle="By installed build">
        {preview ? (
          <ul className="space-y-3 text-sm">
            {previewRows(preview).map((row) => (
              <li key={row.builds} className="flex items-start gap-3">
                <Smartphone className="mt-0.5 h-4 w-4 shrink-0 text-slate-500" aria-hidden />
                <span>
                  <span className="font-semibold text-ink">{row.builds}: </span>
                  {row.text}
                </span>
              </li>
            ))}
          </ul>
        ) : (
          <p className="flex items-start gap-2 text-sm text-slate-600">
            <Info className="mt-0.5 h-4 w-4 shrink-0" aria-hidden />
            Fill in the newest version to see what each phone will show.
          </p>
        )}
        <p className="mt-4 text-xs text-slate-500">
          A person can see the installed version and build at the bottom of the Profile tab in the app.
        </p>
      </Card>
    </div>
  );
}

/** Build ranges and what phones with them show. */
function previewRows(c: AppConfig): { builds: string; text: string }[] {
  const range = (from: number, to: number) => (from === to ? `Build ${from}` : `Builds ${from}–${to}`);
  const rows: { builds: string; text: string }[] = [];
  const firstAllowed = c.minBuild ?? 1;
  if (c.minBuild != null && c.minBuild > 1) {
    rows.push({ builds: range(1, c.minBuild - 1), text: "stop and show only “Please update the app”." });
  }
  if (c.latestBuild - 1 >= firstAllowed) {
    rows.push({
      builds: range(firstAllowed, c.latestBuild - 1),
      text: `show a strip “Version ${c.latestVersion} of the app is available” with Update and Later.`,
    });
  }
  rows.push({ builds: `Build ${c.latestBuild} and newer`, text: "nothing — up to date." });
  return rows;
}
