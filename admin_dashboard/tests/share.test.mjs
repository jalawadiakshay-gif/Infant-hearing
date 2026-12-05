// Sharing ASHA sign-in details on WhatsApp.
//   npm test
import assert from "node:assert/strict";
import { test } from "node:test";
import { ashaLoginMessage, whatsappLink } from "../lib/share.ts";

const login = { name: "Savita", phone: "9845012345", ashaId: "ASHA-1023", pin: "789695" };

test("message contains the ASHA ID, PIN and how to sign in", () => {
  const m = ashaLoginMessage(login);
  assert.match(m, /Namaste Savita/);
  assert.match(m, /ASHA ID: ASHA-1023/);
  assert.match(m, /PIN: 789695/);
  assert.match(m, /choose "ASHA Worker"/);
});

test("WhatsApp link goes to the Indian number with the message filled in", () => {
  const url = whatsappLink(login.phone, "Hi & bye");
  assert.equal(url, "https://wa.me/919845012345?text=Hi%20%26%20bye");
});

test("numbers written with +91, spaces or dashes still work", () => {
  assert.equal(whatsappLink("+91 98450-12345", "x"), "https://wa.me/919845012345?text=x");
});

test("an invalid number gives no link (never a chat with the wrong person)", () => {
  for (const bad of ["", "12345", "5845012345", "98450123456", "abc"]) {
    assert.equal(whatsappLink(bad, "x"), null, bad);
  }
});
