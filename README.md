<h1 align="center">
  <img src="https://img.shields.io/badge/Baalshravya-Early%20Infant%20Hearing%20Screening-6C63FF?style=for-the-badge&logo=flutter&logoColor=white" alt="Baalshravya"/>
</h1>

<p align="center">
  <strong>बालश्रव्य</strong> — from Sanskrit <em>bāla</em> (child) and <em>śravya</em> (hearing)
</p>

<p align="center">
  Smartphone-based early hearing screening for infants, built for community health work in India.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-Android-02569B?style=flat-square&logo=flutter"/>
  <img src="https://img.shields.io/badge/Firebase-FFCA28?style=flat-square&logo=firebase&logoColor=black"/>
  <img src="https://img.shields.io/badge/Next.js-16-000000?style=flat-square&logo=next.js"/>
  <img src="https://img.shields.io/badge/Languages-4-orange?style=flat-square"/>
  <img src="https://img.shields.io/badge/Works-offline-2E7D32?style=flat-square"/>
</p>

---

## 📖 Overview

**Baalshravya** helps parents and ASHA workers (community health workers) do the first steps of infant hearing screening with an ordinary Android phone:

- 📋 **Risk questionnaire**: questions based on JCIH risk factors and the baby's age
- 🧪 **BOA test** (Behavioural Observation Audiometry): the phone plays a sound and the camera watches the baby's reaction

Every result leads to a next step, either a repeat visit or a hospital referral, which can be followed in the app and on a web dashboard for programme staff. Doctors and district officials get read-only access to the dashboard.

> ⚠️ Baalshravya is a **screening aid, not a diagnosis**. It has not yet been validated on real infants, and the test sounds are not yet calibrated for each phone model.

---

## 🏗️ Architecture

![Architecture Diagram](baalshravya_architecture_final.jpg)

```
📦 Baalshravya
 ┣ 📱 Flutter app (Android)  Parents and ASHA workers, works offline
 ┣ 🔥 Firebase               Authentication, Cloud Firestore (offline cache),
 ┃                           Cloud Storage, Crashlytics, security rules
 ┗ 🖥️ Admin dashboard        Next.js on Vercel, Firebase Admin SDK on the server
```

---

## ✨ Key Features

### 🧪 BOA Test
- The person presses **70, 45 or 90 dB**. The phone plays a 3-second **warble tone** or a spoken **"ba ba ba"**, and the protocol suggests the next sound.
- An **on-device motion engine** compares the camera video of those 3 seconds with the 3 seconds before the sound (about 15 frames per second, 64 × 48 grayscale).
- **The camera suggests, the person decides.** Every answer stores who decided it, the camera's suggestion and the motion trace.
- Google ML Kit face detection optionally reads eye state when a face is visible. The gyroscope rejects frames where the phone moved, and the microphone measures background noise.
- Silent catch trials check for false reactions.
- Outcomes: ✅ Favorable Hearing Response / ⚠️ Monitor / 🔴 Suspected Hearing Loss (stored as Pass / Monitor / Refer).
- The session video is recorded only with the guardian's consent.

> The dB values are the app's relative sound levels, not calibrated hearing levels.

### 📋 Questionnaire
- 5 sections, with age-banded questions covering 0–12 months
- Yes / No answers; each scored question adds one risk point
- Result: **PASS** (risk up to 30%), **MONITOR** (up to 60%), **REFER** (above 60%)

### 👩‍⚕️ For ASHA workers
- Register babies one at a time or in batches at a camp
- See their own babies and the babies the programme assigned to them
- Plan follow-up visits and referrals on the 1-3-6 timeline, with reminders on the phone
- Monthly report

### 📄 PDF Reports
- A report for each BOA test and questionnaire, built from the saved record
- A child report and the ASHA worker's monthly report
- Reports and videos upload in the background through a queue that survives app restarts

### 💬 Offline chatbot
- Answers 26 topics in 4 languages without internet; danger signs are checked first

### 🖥️ Admin Dashboard (Next.js)
- Babies, referrals and home visits, with analytics
- ASHA worker accounts; assigning family-registered babies to a worker, also matched by village
- WhatsApp visit reminders and sharing of ASHA sign-in details
- Read-only access for doctors and district officials; district viewers see only their district
- Account deletion on request, an activity log, app update settings, and public privacy and delete-account pages
- Sign-out after 30 idle minutes

### 🔐 Sign-in and data protection
- Phone OTP, e-mail and password, Google, and ASHA ID with a PIN
- Offline unlock with a salted PBKDF2 hash
- Firestore and Storage **security rules**: each user sees only their own babies and the babies assigned to them, and saved test results cannot be changed
- Account deletion removes the server records and then the phone's copy; no cloud backup of app data

### 🌐 Languages
English, Hindi, Kannada and Marathi, switchable on the first screen, Home and Profile.

---

## 🛠️ Tech Stack

| Category | Technology |
|----------|-----------|
| **App** | Flutter / Dart (Android) |
| **State and navigation** | Provider (ChangeNotifier), GoRouter |
| **Backend** | Firebase Authentication, Cloud Firestore, Cloud Storage, Crashlytics |
| **Camera and vision** | camera, on-device motion engine, Google ML Kit face detection |
| **Audio** | audioplayers (WAV stimuli), flutter_tts, speech_to_text |
| **Reports and video** | pdf, printing, video_compress |
| **Dashboard** | Next.js 16, React 19, TypeScript, Firebase Admin SDK |
| **Hosting** | Vercel (dashboard), Firebase App Distribution (app for testers) |

---

## 📁 Project Structure

```
Infant_hearing/
├── infant_hearing_app/          # Flutter app
│   ├── lib/
│   │   ├── core/                # Theme, localization, clinical rules, updates
│   │   ├── data/                # Firestore services and models
│   │   └── features/            # auth, boa, questionnaire, asha, chatbot, …
│   ├── assets/audio/            # Test sounds: tone and voice at 45/70/90 dB
│   └── test/                    # Unit and widget tests
├── admin_dashboard/             # Next.js dashboard (app/, components/, lib/, tests/)
├── migration_scripts/           # Firestore migration scripts
├── branding/                    # Logo files
├── firestore.rules              # Firestore security rules
└── storage.rules                # Cloud Storage security rules
```

---

## 🚀 Getting Started

### Prerequisites
- Flutter SDK (Dart 3.2 or newer) and Android Studio or VS Code
- Node.js 22 for the dashboard
- A Firebase project with Authentication, Firestore and Storage

### Mobile app

```bash
git clone https://github.com/jalawadiakshay-gif/Infant-hearing.git
cd Infant-hearing/infant_hearing_app
flutter pub get
flutter run
```

The Firebase app configuration (`google-services.json`, `firebase_options.dart`) is in the repo. It is not secret; access is controlled by the security rules. To use your own Firebase project, replace both files.

### Admin dashboard

```bash
cd admin_dashboard
npm install
cp .env.local.example .env.local   # then fill in your Firebase Admin credentials
npm run dev
```

> ⚠️ Secrets such as the service-account key and `.env.local` are **not** in this repo.

### Tests

```bash
cd infant_hearing_app && flutter test     # 405 tests
cd admin_dashboard && npm test            # 67 tests
```

The security rules are tested separately on the Firebase Emulator Suite (152 checks).

---

## 📊 Project Statistics

| Metric | Value |
|--------|-------|
| Code | ~31,000 lines of Dart, ~11,000 lines of TypeScript |
| App screens | 31 |
| Automated tests | 472 (405 app + 67 dashboard) |
| Security-rule checks | 152 |
| Languages | 4 |
| Chatbot topics (offline) | 26 |
| Test sounds | 6 (tone and voice at 45 / 70 / 90 dB) |

---

## 🔮 Roadmap

- [ ] Clinical validation: compare the app's results with OAE and ABR hospital tests
- [ ] Calibrate the test sounds for each phone model with a sound level meter
- [ ] A trained reaction-detection model, using clinician-labelled videos recorded with consent
- [ ] Review of the Hindi, Kannada and Marathi texts by native speakers
- [ ] Release signing and Play Store publication
- [ ] iOS version

---

## 👥 Contributors

<a href="https://github.com/jalawadiakshay-gif">
  <img src="https://github.com/jalawadiakshay-gif.png" width="50" style="border-radius:50%"/>
</a>
<a href="https://github.com/Abhinav-Angadi">
  <img src="https://github.com/Abhinav-Angadi.png" width="50" style="border-radius:50%"/>
</a>

---

## 📜 License

All rights reserved © 2026 Baalshravya Team.

---

<p align="center">
  Made with ❤️ for early hearing care in India
</p>
