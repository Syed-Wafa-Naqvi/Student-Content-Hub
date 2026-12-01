# Student-Content-Hub

A full-stack, enterprise-grade academic platform built for students and faculty.
Consists of a **Flutter (Dart)** cross-platform client (Web, Desktop, Mobile) and a robust **Django REST Framework (Python)** backend with SQLite/PostgreSQL support, JWT authentication, and automated SHA-256 deduplication.

---

## 🚀 Quick Start (1-Click Run)

### 0. Environment Setup
Copy the example environment files before running:
- **Flutter**: `cp .env.example .env`
- **Django**: `cp backend/.env.example backend/.env`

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

### 3. Resource Vault & Document Viewer
- Upload documents (PDF, DOCX, PPTX, TXT) with title, course code, department, semester, and category.
- Inline PDF reader & document download manager.
- SHA-256 file hashing for instant duplicate detection and version history tracking.
- Interactive 5-star rating system and bookmarking.
- Community reporting modal for flagging inaccurate or corrupted files.

### 4. Admin Hub & Moderation
- Visible exclusively to approved administrators.
- Approve or reject pending admin registration requests.
- Moderate flagged/reported community resources.

### 5. Student Workspace & Customization
- Course review progress checklists with persistence via local storage.
- Customization toggles: Dark/Light Mode, Notifications, Account Security, Academic Affiliation.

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
# Run all Django unit tests across authentication, resources, ratings, reports
backend/env/bin/python backend/manage.py test authentication resources ratings reports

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
  *(Automatically detects and adapts for Android Emulator `10.0.2.2` when needed).*
- Backend configuration is located in `backend/core_project/settings.py`.
- Media files are uploaded to `backend/media/resources/`.
