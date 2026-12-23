# Matric Mock

**Practise the real November papers.** Matric Mock is an offline-first Android app
for South African Grade 12 learners. It gives you full CAPS mock papers, a timed
exam engine with integrity monitoring, marking guidelines, AI marking and clean
PDF exports.

Built with Flutter. Android only. minSdk 24, targetSdk 35, compileSdk 36
(current camera, ML Kit and sqflite plugins require compileSdk 36; targetSdk stays
at 35 as required). Package id: `com.steamytooolz.matricmock`.

## Download

Signed release APK (always the newest build):

**https://github.com/steamytooolz-commits/matric-mock/releases/latest/download/app-release.apk**

## Screenshots

Screens, in the order you meet them:

| Screen | What it shows |
| --- | --- |
| Onboarding and consent | Privacy-first setup, integrity notice, optional camera consent |
| Dashboard | November countdown, readiness rings, streak, XP and badges |
| Subjects | Four subjects with official paper structures |
| Paper library | Built-in and AI papers, moderation state, PDF export |
| Exam engine | Countdown, sections, palette, word counters, live monitor |
| Results | CAPS level, section breakdown, strengths, manual or AI marking |
| Practice | Topic drill with instant memo feedback |
| Flashcards | Subject cards and formula sheet |
| Integrity report | Risk score, event timeline and PDF export |
| Settings | AI endpoints and models per role, proctoring, extra time |

> Screenshots are captured from a device run (`flutter run`); the app UI is a
> dark, high-contrast Material 3 design with a colour per subject. No stock
> images are shipped: the interface is built entirely from widgets.

## Features

### Subjects and papers
- Four subjects with the official CAPS paper structure: English Home Language,
  Mathematical Literacy, Tourism and Consumer Studies.
- One complete built-in paper per subject, with real questions and a full memo.
  These work with **no AI key**.
- Generate many fresh full papers with AI, in the official structure and mark
  total.
- Optional practical/PAT paper per Tourism and Consumer Studies, labelled as such.

### AI roles (OpenAI-compatible)
- **Exam Setter** writes a full paper as structured JSON. The app validates
  sections, marks, MCQ options, memo completeness and totals before saving, and
  asks the model to repair a failed paper once or twice.
- **Reviewer / Moderator** checks the paper for mark totals, CAPS alignment,
  cognitive spread, clarity, language, duplicates and memo completeness. It
  returns a report with a score and fixes. A paper is only *approved* after
  review. The app can apply the fixes with AI.
- **Live Exam Moderator** reads the cheat-detection event stream during a timed
  exam and writes short risk notes with a cheap model. Rules-based detection and
  warnings work without AI.
- **AI Marker** marks open answers against the memo and rubric, with marks and
  feedback. You can open the memo, adjust any mark, or mark manually.

Each role has its own model. Any OpenAI-compatible base URL works, including
keyless endpoints such as `https://g4f.space/v1` (leave the key empty).
No key is hardcoded.

### Exam engine
- Timed mock exams with the official duration, countdown, auto-save on every
  answer change, and resume after the app is killed.
- Question palette with answered / flagged / unanswered, per-section navigation,
  mark allocation, MCQ taps, structured answers, essays, data-response tables and
  word counters.
- Extra time for concessions. Pause is only allowed in practice mode.
- Auto-submit when time is up. Results show per-question marks, percentage, CAPS
  achievement level 1-7, strengths and weak topics.
- Practice mode: untimed topic drills with instant feedback, plus flashcards and
  a formula sheet per subject.
- Dashboard: readiness per subject, recent scores, average, streak, XP, badges,
  November countdown, progress rings and confetti.

### Real-time integrity monitoring (offline)
- `FLAG_SECURE`: blocks screenshots and screen recording during exams.
- Logs leaving the app, screen off, app switches, split screen, picture-in-picture,
  overlays, display changes, rotation, keyboard changes, paste attempts, three or
  more fingers, long gestures, volume keys and screenshot attempts.
- Warns on debugger/ADB, rooted devices and emulators.
- Optional front-camera presence check with consent: a low-resolution still every
  25 seconds, checked on-device with ML Kit for no face or multiple faces. The
  photo is deleted immediately. Off by default.
- Copy, cut and paste are blocked in exam answer fields; paste attempts are
  detected by text-jump analysis.
- Every event is stored in SQLite with time, type, severity and risk weight. Risk
  rises in real time with escalating warnings (warning, final warning, optional
  auto-submit). A live monitor timeline is visible during the exam.
- An Integrity Report is generated after every timed exam.

### PDF exports
- Exam paper: cover, instructions, structure, questions and answer spaces.
- Marking guideline / memo.
- Learner answer script with marks and feedback.
- Results and readiness report with section and topic bars.
- Integrity report with the event timeline and risk rating.

All PDFs have headers, footers and page numbers. They are saved in the app's
documents folder and shared with the Android share sheet.

## CAPS values used

Verified against the DBE 2021 Grade 12 Examination Guidelines and recent November
papers.

| Subject | Paper | Duration | Marks | Structure |
| --- | --- | --- | --- | --- |
| English Home Language | P1 Language in Context | 2 h (120 min) | 70 | A Comprehension 30, B Summary 10, C Language 30 |
| English Home Language | P2 Literature | 2 h 30 (150 min) | 80 | A Poetry 30, B Novel 25, C Drama 25 |
| English Home Language | P3 Writing | 3 h (180 min) | 100 | A Essay 50, B Two transactional texts 2 x 25 |
| Mathematical Literacy | P1 | 3 h (180 min) | 150 | Q1 short Level 1 30; Finance 60%, Data 35%, Probability 5% |
| Mathematical Literacy | P2 | 3 h (180 min) | 150 | Q1 short Level 1 30; Maps and plans 40%, Measurement 55%, Probability 5% |
| Tourism | Written paper (P1) | 3 h (180 min) | 200 | A 40, B Map work / tour planning / foreign exchange 50, C Attractions / heritage / marketing 50, D Sectors / sustainable 30, E Domestic, regional, international / communication 30 |
| Tourism | PAT practical (P2) | 120 min session | 100 | Research 30, Tour planning 40, Presentation 30 |
| Consumer Studies | Written theory (P1) | 3 h (180 min) | 200 | A 40, Consumer 40, Food and Nutrition 40, Clothing 20, Housing 20, Entrepreneurship 40 |
| Consumer Studies | Practical PAT (P2) | 3 h (180 min) | 100 | Food Production 100 in 3 h; Clothing: 1 h layout and cutting (6) + 3 h practical (94) |

**Note on Tourism and Consumer Studies:** each has ONE written theory paper of
200 marks and 3 hours in November, not two written papers. Their practical
component is the PAT. The app labels the PAT as Paper 2 and presents it as a
practical task, not as a second written exam.

## Setup

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

Requirements: Flutter 3.50+ (Dart 3.14), Android SDK 35, JDK 17.

The app seeds its four sample papers on first launch. No account, no server and
no network are needed unless you use AI.

The launcher icon, adaptive icon and splash screen are generated from
`assets/icon/`. To change them, edit `tools/make_icon.py`, run it, then run
`dart run flutter_launcher_icons` and `dart run flutter_native_splash:create`.

## How to add AI keys

1. Open **Settings → AI endpoint**.
2. Enter a base URL, e.g. `https://api.openai.com/v1` or `https://g4f.space/v1`.
3. Enter an API key. For keyless endpoints, leave it empty.
4. Tap **Test and load models**, then choose a model for each role:
   Exam Setter, Reviewer, Live Moderator, AI Marker.
5. Turn on **Enable AI features**.

Keys are stored only in the app's local SQLite database on the device. They are
never in the source code or the APK build.

## Build and release

```bash
flutter build apk --release
```

The GitHub Actions workflow `.github/workflows/release.yml` runs `flutter analyze`,
`flutter test`, builds a signed release APK and publishes it to the fixed
`latest-apk` release tag with the asset name `app-release.apk` on every push to
`main`.

Release secrets (repository → Settings → Secrets and variables → Actions):

| Secret | Value |
| --- | --- |
| `KEYSTORE_BASE64` | Base64 of the release keystore (`base64 -w0 keystore.jks`) |
| `KEYSTORE_PASSWORD` | Keystore and key password |
| `KEY_ALIAS` | Key alias |

The keystore is the long-term signing key. Keep it safe: updates must be signed
with the same key to install over older versions.

## Project structure

```
lib/
  ai/            OpenAI-compatible client, setter, reviewer, marker, live moderator
  core/          theme and utilities
  data/          models, CAPS data, sample papers, SQLite, settings, validator
  services/      exam timer, integrity engine, native security, presence, PDF, XP
  state/         Riverpod providers and the exam controller
  ui/            screens and shared widgets
test/            marks, timer, risk scoring, JSON validation, widget tests
android/         Kotlin security bridge, signing config, SDK 35
```

## Tests

`flutter test` covers:
- official mark totals and section structures for all papers,
- the built-in sample papers (totals, memos, MCQ indexes, JSON round trip),
- timer maths, extra time and expiry,
- cheat-detection risk weights, escalation, auto-submit thresholds and reports,
- AI JSON extraction, paper validation and repair conditions,
- widget tests for onboarding consent and the progress ring.

`flutter analyze` passes with no issues.

## Privacy and limits

- All data stays on the device. There is no analytics and no backend.
- Integrity monitoring is a signal, not proof. Reports say so.
- The camera presence check is optional, consented, on-device and deletes its
  photos.
- Matric Mock is an independent study tool. It is not affiliated with or endorsed
  by the Department of Basic Education or Umalusi. Practice results are not
  official results.

## Licence

MIT. See [LICENSE](LICENSE).
