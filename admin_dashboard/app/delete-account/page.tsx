import type { Metadata } from "next";
import { ContactLine, List, PublicPage, Section, supportEmail } from "@/components/public-page";

export const metadata: Metadata = {
  title: "Delete your account — Baalshravya",
  description: "How to delete your Baalshravya account and your babies' records.",
};

export default function DeleteAccountPage() {
  const email = supportEmail();
  return (
    <PublicPage title="Delete your Baalshravya account" updated="6 December 2026">
      <p>
        Parents and guardians can ask for their Baalshravya account and their babies&apos; records to be deleted at any
        time.
      </p>

      <Section title="In the app">
        <List>
          <li>
            Open the Baalshravya app and go to <strong>Profile</strong>.
          </li>
          <li>
            Under <strong>Your data</strong>, tap <strong>Delete my account</strong>, read the message and tap{" "}
            <strong>Ask to delete</strong>.
          </li>
          <li>Until the team has deleted your data, you can cancel the request on the same screen.</li>
        </List>
      </Section>

      <Section title="Without the app">
        <ContactLine />
        {email && (
          <p>
            Write from the mobile number or e-mail address you used in the app if you can, and tell us your name and your
            baby&apos;s name, so that we delete the right account. We may call you to confirm the request.
          </p>
        )}
      </Section>

      <Section title="What is deleted">
        <List>
          <li>Your sign-in and your profile (name, phone number, e-mail and other details).</li>
          <li>
            The babies you added, with all their screening results, questionnaire answers, PDF reports, test videos, home
            visits and hospital referrals.
          </li>
          <li>
            The copy the app keeps on your phone (records, reports and test videos): the app removes it the next time
            the phone is online with the app open.
          </li>
        </List>
        <p>
          Deleted records cannot be brought back. Save or share any reports you want to keep before you ask. Babies
          registered by an ASHA worker are part of the government health programme and are not deleted by this request;
          ask your ASHA worker or health centre about those records.
        </p>
      </Section>

      <Section title="What is kept">
        <p>
          A note that an account was deleted, with the date and the number of records removed, but without your name,
          phone number or your babies&apos; details. Copies of reports that you shared yourself (for example on WhatsApp or
          with a hospital) are outside our control.
        </p>
      </Section>
    </PublicPage>
  );
}
