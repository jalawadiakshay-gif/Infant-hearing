// Screening report helpers shared by the pages (no dependencies, so the
// logic tests can import it directly).

/**
 * Short report number printed on the PDF, e.g. "Q-1A2B3C4D" / "BOA-1A2B3C4D".
 * Must stay identical to `reportNumber()` in the app
 * (infant_hearing_app/lib/features/records/services/screening_report_archive.dart).
 */
export function reportNumber(type: "q" | "boa", screeningId: string): string {
  const id = screeningId.replace(/-/g, "");
  return `${type === "boa" ? "BOA" : "Q"}-${(id.length > 8 ? id.slice(0, 8) : id).toUpperCase()}`;
}

/** Local calendar date as YYYY-MM-DD. */
export function ymd(d: Date): string {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
}

/** File name for a downloaded report, e.g. Baalshravya_BSV-MH-2606-ABC123_Questionnaire_2026-05-20.pdf */
export function reportFileName(s: { type: "q" | "boa"; date: string | null; childCode: string | null; screeningId: string }): string {
  const who = (s.childCode ?? reportNumber(s.type, s.screeningId)).replace(/[^A-Za-z0-9-]+/g, "_");
  const test = s.type === "boa" ? "BOA-test" : "Questionnaire";
  const day = s.date && !Number.isNaN(new Date(s.date).getTime()) ? `_${ymd(new Date(s.date))}` : "";
  return `Baalshravya_${who}_${test}${day}.pdf`;
}
