import type { Metadata } from "next";
import Link from "next/link";
import { ContactLine, List, PublicPage, Section } from "@/components/public-page";

export const metadata: Metadata = {
  title: "Privacy policy — Baalshravya",
  description: "What the Baalshravya infant hearing screening app collects, why, who can see it and how to delete it.",
};

// Keep this page in step with the app (Profile → Privacy & data) and with the
// Google Play "Data safety" form. Have the project team and guide review it.
export default function PrivacyPage() {
  return (
    <PublicPage title="Privacy policy" updated="6 December 2026">
      <p>
        Baalshravya is an early infant hearing screening programme. Parents and ASHA workers use the Baalshravya mobile
        app to register babies, check their hearing with a questionnaire and a behavioural observation test, and plan
        home visits and hospital referrals. The programme team uses an administration website to follow up babies who
        need help. This policy explains what information is collected, why, who can see it and how you can have it
        deleted.
      </p>

      <Section title="What we collect">
        <List>
          <li>
            <strong>Your account:</strong> name, mobile number, and if you give them, e-mail address, relationship to the
            baby, emergency contact and preferred hospital. For ASHA workers: ASHA ID, health centre, village and district.
          </li>
          <li>
            <strong>Your baby:</strong>{" "}
            name, date of birth, gender, parent&apos;s name and phone number, village, RCH number
            (optional), and birth details that affect hearing, such as birth weight, weeks of pregnancy at birth and NICU
            stay.
          </li>
          <li>
            <strong>Screening results:</strong> questionnaire answers, the reactions seen in the hearing test, the result,
            and a PDF report of each screening.
          </li>
          <li>
            <strong>Test video (only with consent):</strong> if the parent or guardian agrees before the test, a video of
            the baby during the hearing test is saved for a doctor to review. It has no sound. Without consent no video is
            saved.
          </li>
          <li>
            <strong>Follow-up:</strong> home visits, hospital referrals and their results.
          </li>
          <li>
            <strong>Crash reports:</strong>{" "}
            so that crashes can be found and fixed, the app sends technical information to Google Firebase Crashlytics: a
            report when the app crashes (the error, the app version, and the phone model and Android version) and a short
            note each time the app is opened, used to count how often it crashes. Names, phone numbers and babies&apos;
            records are not added.
          </li>
        </List>
      </Section>

      <Section title="Camera, microphone and notifications">
        <List>
          <li>
            The camera is used only during the hearing test, to watch for the baby&apos;s reactions. This is worked out
            on the phone; pictures are not stored unless the guardian agreed to a test video.
          </li>
          <li>
            The microphone checks that the room is quiet enough for the test (only the loudness is measured; nothing is
            recorded) and lets you ask the health assistant a question by voice, if you choose. Voice questions are turned
            into text by your phone&apos;s speech recognition service (for example Google). The assistant&apos;s answers are
            built into the app and work without internet.
          </li>
          <li>Reminders are scheduled on your phone. They are not sent through our servers.</li>
        </List>
      </Section>

      <Section title="Why we use it">
        <p>
          Only to screen babies&apos; hearing, make the screening reports, remind families and ASHA workers about visits
          and hospital tests, follow up babies who need help, and count programme results (for example how many babies
          were screened in a month). We do not sell your information, show advertising, or use tracking or advertising
          tools.
        </p>
      </Section>

      <Section title="Who can see it">
        <List>
          <li>You can see the babies you registered and their records.</li>
          <li>
            An ASHA worker can see the babies that worker registered, and babies the programme team assigned to that worker
            (for example a baby registered by its family in the worker&apos;s village).
          </li>
          <li>
            Authorised members of the programme team can see all records in the administration website, to follow up
            babies. Every account change and every screening report they open is logged.
          </li>
          <li>
            Doctors and district health officials of the programme can be given read-only access to the administration
            website, for their district or for all districts. They cannot change records, and every screening report they
            open is logged.
          </li>
          <li>
            Other hospitals and doctors see a report only when you or your ASHA worker share it with them (for example on
            WhatsApp or printed).
          </li>
        </List>
      </Section>

      <Section title="Where it is stored and how it is protected">
        <p>
          Records are stored with Google Firebase (Authentication, Cloud Firestore and Cloud Storage), which encrypts
          data while it is sent and while it is stored. Access rules let each account read only its own records (and an
          ASHA worker those of the babies assigned to that worker). So that the app works without internet, a copy of your
          own records is kept in the app&apos;s private storage on your phone; it is not included in phone backups, and the
          app removes it once the account has been deleted. The administration website signs out automatically after 30
          minutes without use.
        </p>
      </Section>

      <Section title="How long we keep it">
        <p>
          We keep records while your account exists, so that babies can be followed up until their hearing has been
          checked. When an account is deleted, its records are deleted as described on the{" "}
          <Link href="/delete-account" className="font-semibold text-brand-700 underline">
            account deletion page
          </Link>
          .
        </p>
      </Section>

      <Section title="Your choices and rights">
        <List>
          <li>See your records in the app, and correct your details under Profile.</li>
          <li>Say no to the test video, before every test.</li>
          <li>
            Ask for your account and your babies&apos; records to be deleted: in the app under{" "}
            <strong>Profile → Delete my account</strong>, or as explained on the{" "}
            <Link href="/delete-account" className="font-semibold text-brand-700 underline">
              account deletion page
            </Link>
            .
          </li>
        </List>
      </Section>

      <Section title="Children">
        <p>
          The app is meant for parents, guardians and health workers, not for children to use. Babies&apos; information is
          entered by their parent or guardian, or by an ASHA worker with the family&apos;s agreement, as part of the
          screening programme.
        </p>
      </Section>

      <Section title="Changes to this policy">
        <p>If we change this policy, we will update this page and the date at the top.</p>
      </Section>

      <Section title="Contact">
        <ContactLine />
      </Section>
    </PublicPage>
  );
}
