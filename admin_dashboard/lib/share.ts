/**
 * Sharing an ASHA worker's sign-in details from the dashboard.
 *
 * No SMS service is used (that would cost money): the admin's own WhatsApp
 * opens with the message already written to the worker's number, and the
 * admin presses Send.
 */

export type AshaLogin = { name: string; phone: string; ashaId: string; pin: string };

/** The message an ASHA worker receives with their sign-in details. */
export function ashaLoginMessage({ name, ashaId, pin }: AshaLogin): string {
  return [
    `Namaste ${name.trim()},`,
    "",
    "Your Baalshravya app sign-in details:",
    `ASHA ID: ${ashaId}`,
    `PIN: ${pin}`,
    "",
    'Open the Baalshravya app, choose "ASHA Worker" and sign in (the first time needs internet).',
    "You can change the PIN in the app: Profile → Change PIN.",
    "Please do not share this PIN with anyone.",
  ].join("\n");
}

/**
 * WhatsApp "click to chat" link to an Indian mobile number with the message
 * filled in. Accepts 10 digits, or 12 digits starting with 91. Returns null
 * for anything else, so the page never opens a chat with a wrong number.
 */
export function whatsappLink(phone: string, text: string): string | null {
  const digits = phone.replace(/\D/g, "");
  const local = digits.length === 12 && digits.startsWith("91") ? digits.slice(2) : digits;
  if (!/^[6-9]\d{9}$/.test(local)) return null;
  return `https://wa.me/91${local}?text=${encodeURIComponent(text)}`;
}
