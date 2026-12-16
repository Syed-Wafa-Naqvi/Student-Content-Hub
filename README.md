# Student-Content-Hub

A full-stack, enterprise-grade academic platform built for students and faculty.
Consists of a **Flutter (Dart)** cross-platform client (Web, Desktop, Mobile) and a robust **Django REST Framework (Python)** backend with SQLite/PostgreSQL support, JWT authentication, and automated SHA-256 deduplication.

---

## 🚀 Quick Start (1-Click Run)

### 0. Environment Setup
Copy the example environment files before running:
- **Flutter**: `cp .env.example .env`
- **Django**: `cp backend/.env.example backend/.env`

Then replace placeholder values locally:
- Set a unique Django `SECRET_KEY` and your local `EMAIL_HOST_USER` / `EMAIL_HOST_PASSWORD` in `backend/.env`.
- Set the backend and media URLs for the new laptop or network in `.env`.
- Firebase app configuration is supplied through `lib/firebase_options.dart` and `android/app/google-services.json`; these are client configuration files, not server/admin credentials. Firebase API keys should still be restricted by package/application restrictions in Firebase/Google Cloud Console.
- Enable **Firebase AI Logic (Gemini Developer API)** and configure App Check in the Firebase Console for live AI features. App Check debug tokens belong in `.env` locally, not in Git.
- Never commit `.env`, `backend/.env`, `backend/db.sqlite3`, `backend/media/`, signing keys, or service-account JSON files.

After cloning, install dependencies and initialize the backend:
```bash
flutter pub get
cd backend
python3 -m venv env
source env/bin/activate
pip install -r requirements.txt
python manage.py migrate
python manage.py createsuperuser
cd ..
```

### 1. Start the Backend Server (Terminal 1)
- **macOS / Linux**:
  ```bash
  ./run_backend.sh
  ```
- **Windows**:
  Double-click `run_backend.bat` (or run in Command Prompt):
  ```cmd
  run_backend.bat
  ```
*The backend script automatically applies database migrations and starts the Django server at `http://127.0.0.1:8000/`.*

### 2. Start the Flutter Application (Terminal 2)
- **macOS / Linux**:
  ```bash
  ./run.sh
  ```
- **Windows**:
  Double-click `run.bat` (or run in Command Prompt):
  ```cmd
  run.bat
  ```
*The script checks Flutter, runs `flutter pub get`, and launches the app in Chrome or your default connected device.*

---

## 🔑 Accounts & Credentials

| Role | Username / Identifier | Notes |
|---|---|---|
| **Super Admin** | Created via `python manage.py createsuperuser` | Has access to Admin Hub, approvals, and report moderation (set `role='admin'` and `is_approved=True` if created via CLI) |
| **New Student** | Any student email | Minimum 8 chars (letters + numbers); register via 6-digit OTP |

---

## 🎯 Verified Core Features

### 1. Academic Departments (Main Page)
- Features the 3 primary departments:
  - **Computer Science** (Algorithms & Code)
  - **Artificial Intelligence** (Machine Learning & Neural Nets)
  - **IT** (Information Technology, Cloud & Networks)
- **Fully Responsive**: Adapts seamlessly from ultra-wide 4K monitors down to compact mobile viewports (Desktop 3-column grid, Tablet 2+1 layout, Mobile touch-friendly stacked cards).
- Tapping any department card immediately filters the search feed for that department.

### 2. Strict Department & Semester Dropdowns
- **Dropdowns Only**: Users cannot type or create arbitrary departments.
- **Departments**: `Computer Science`, `Artificial Intelligence`, `IT`.
- **Semesters**: `Semester 1` through `Semester 8`.
- Enforced across:
  - Student Registration form (`AuthScreen`)
  - Document Upload modal (`UploadNoteModal`)
  - Profile Settings screen (`MySettingsScreen`, where students can view and update their department and semester)

### 3. Resource Vault, Trust Badges & Document Viewer
- Upload documents (PDF, DOCX, PPTX, TXT, images) with title, course code/autocomplete, department, semester, and category.
- **Trust Badges & Admin Verification**: Resources display `Verified`, `Trusted`, `Disputed`, or `Unverified` badges across the Feed, Vault, and Inspector; Feed supports filtering by trust badge and sorting by **Most trusted**. Approved admins can verify/unverify resources.
- **Note Requests**: Students can browse open requests, filter by course/department, upvote (`+1`), close/reopen their own requests, and submit new requests (auto-fulfilled when a matching resource is uploaded).
- **Notifications**: Top-bar bell icon with unread count badge, notifications list, mark one/all as read, and tap-to-open linked resources.
- **Contributor Points & Leaderboard**: Track personal points and recent point events in Settings, alongside a per-department **Top contributors** leaderboard.
- **Forgot Password**: 6-digit OTP password reset flow from the sign-in screen.
- Inline PDF reader & document download manager with SHA-256 deduplication, version history, 5-star ratings, bookmarking, and community reporting.

### 4. Admin Hub & Moderation
- Visible exclusively to approved administrators.
- Approve or reject pending admin registration requests.
- Moderate flagged/reported community resources.

### 5. Student Workspace & Customization
- Course review progress checklists with persistence via local storage.
- Customization toggles: Dark/Light Mode, Notifications, Account Security, Academic Affiliation.

### 6. Firebase AI & Intelligent Study Suite
Powered by **Firebase AI Logic (Gemini Developer API on Spark free plan)** with full result persistence in Django SQLite (`/ai/` endpoints) and zero-PII prompt sanitization:
- **AI Page & Document Summarizer (`ViewerScreen` + `AIStudyStudioSheet`)**: Summarize individual PDF pages or full documents (`.pdf` via `pypdf`, `.docx`, `.pptx`, `.txt`) into concise summaries, key takeaways, interactive flip flashcards, hierarchical mind maps, Prerequisite Gap Checks, and Course Exam Pattern Radar.
- **Multilingual & Urdu Script Choice**: Translate and explain concepts in English, **Roman Urdu**, **Nastaliq Urdu (اردو)**, or custom languages—with an explicit Roman vs. Nastaliq prompt whenever Urdu translation is requested.
- **24/7 Grounded Course Tutor (`AIHubScreen`)**: Step-by-step guidance grounded in uploaded syllabus/lecture text rather than dumping answers.
- **Practice Quizzes & Opt-in Weak Topics**: Custom MCQ + short-answer tests with instant AI feedback; weak-topic recording is **strictly opt-in**.
- **AI Study Planner & Portal Helpdesk**: Revision schedules around exam dates, assignment deadlines, and class timetables, plus a 24/7 Portal Helpdesk Chatbot.
- **AI Smart Search**: Natural-language semantic ranking alongside keyword search in the Feed.
- **AI Upload Assistant & Handwriting OCR**: Suggests title, course, department, semester, and resource type from uploaded files, and transcribes handwritten/image notes via Gemini OCR (`/api/ai/resources/<id>/ocr-text/`).
- **Course Q&A with Page Citations (`AIHubScreen`)**: "Ask This Course" mode retrieves relevant page chunks across a course (`/api/ai/courses/<course_code>/retrieve/`), answers strictly from the retrieved context with tappable `[Title – page N]` citations that open the viewer at that page, and saves conversations + sources per user.
- **Explain This (`ViewerScreen`)**: Explain selected text or the current page (`Explain this page`) in the user's chosen language with a bottom sheet and Copy button.
- **Admin Weak-Topic Report (`AdminAIPanel`)**: Anonymous k-anonymity (`>= 5` students) weak-topic report per course (`/api/ai/admin/weak-topics/`) with course filter.
- **Admin AI Moderation & Catalog Audit (`AdminAIPanel`)**: AI report triage with draft moderation notes and AI metadata audit/auto-fix suggestions (restricted to approved admins).

---

## 🧪 Automated Testing & Code Quality

Run tests to verify complete functionality:

### Frontend (Flutter)
```bash
# Run all automated widget and integration tests
flutter test

# Run static code analyzer (0 issues found)
flutter analyze
```

### Backend (Django)
```bash
# Run all Django unit tests across authentication, resources, ratings, reports, and ai_assistant
backend/env/bin/python backend/manage.py test authentication resources ratings reports ai_assistant

# Run end-to-end API smoke suite (uses an isolated test database)
backend/env/bin/python backend/smoke_api.py
```

---

## ⚙️ Configuration & Environment

- Frontend environment settings are stored in `.env`:
  ```ini
  API_BASE_URL=http://127.0.0.1:8000
  MEDIA_BASE_URL=http://127.0.0.1:8000
  ENABLE_LOGGING=true
  ```
  *(Supports Chrome Web, Android USB/Emulator `10.0.2.2`, and ngrok tunnels with automatic `ngrok-skip-browser-warning` header and localhost media URL rewriting).*
- Firebase project (`students-hub-9790a`) is configured in `lib/firebase_options.dart`. Ensure **Firebase AI Logic (Gemini Developer API)** is enabled in Firebase Console before using live AI generation.
- Backend configuration is located in `backend/core_project/settings.py` (`pypdf>=7.0` required in `backend/requirements.txt`). Install `ffmpeg` on the backend host to enable splitting long lecture audio recordings (> 10 minutes) into segments and extracting audio from lecture videos.
- **Optional Whisper Fallback**: To enable offline CPU transcription when Gemini quota is full, install `faster-whisper` (`pip install faster-whisper`) and set `WHISPER_FALLBACK = True` in `backend/core_project/settings.py` (downloads the `small` `int8` model on first run; expect ~0.3–1x real-time speed on CPU).
- Media files are uploaded to `backend/media/resources/`.
