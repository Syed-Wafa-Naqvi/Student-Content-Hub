# Student Content Hub — Code Map

## 1. Folder Structure
- `lib/core/app_core.dart` — Shared theme (`VaultColors`), departments/semesters, Dio client, `AuthUser` & Riverpod providers.
- `lib/main.dart` — Main app entry, `AuthScreen`, `MainAppScaffold`, `VaultHomeScreen` (Dashboard), `SearchFeedScreen`, `StudentWorkspaceScreen` (Workspace & Admin Panel), `MySettingsScreen` (Settings & Points), `UploadNoteModal`, `_LectureAudioToNotesSheet`, `_LectureVideoToTranscriptSheet`, `NotificationsBellButton`, `_NoteRequestsSheet`.
- `lib/features/ai/presentation/ai_hub_screen.dart` — `AIHubScreen` (24/7 Tutor, Ask This Course, Quizzes, Viva Simulator, Study Planner, Portal Helpdesk).
- `lib/features/ai/presentation/ai_study_studio_sheet.dart` — `AIStudyStudioSheet` (Summary, Flashcards, Mind Map, Prerequisites, Exam Pattern).
- `lib/features/ai/presentation/admin_ai_panel.dart` — `AdminAIPanel` (Moderation Triage, Catalog Audit, Weak-Topic Report).
- `lib/features/ai/services/firebase_ai_service.dart` — `VaultAIService` / `FirebaseAIService` (all Gemini calls).
- `lib/features/ai/data/ai_repository.dart` — `AIRepository` (Dio calls to `/api/ai/*`).
- `lib/features/viewer/presentation/screens/viewer_screen.dart` — `ViewerScreen` (PDF/Image/Text viewer + Explain at My Level).
- `backend/authentication/` — Registration, OTP, Login, Forgot Password, Admin Approval.
- `backend/resources/` — Resources, Courses, Versions, Trust Badges, Notifications, Note Requests, Points & Leaderboard.
- `backend/ai_assistant/` — Text cache, Course Q&A retrieval, Similarity check, Tutor/Viva/Quiz/StudyPlan storage, Video→Audio & Quotas.
- `backend/ratings/` & `backend/reports/` — 5-star ratings and moderation reports (including `similarity`).

## 2. Screens & Features
| Screen / Feature | File | Class | Purpose | API Endpoints |
|---|---|---|---|---|
| Dashboard | `lib/main.dart` | `VaultHomeScreen` | Home metrics, departments, recent notes | `GET /api/resources/` |
| Search Feed | `lib/main.dart` | `SearchFeedScreen` | Filter by dept/type/trust badge, AI Smart Search | `GET /api/resources/` |
| Settings | `lib/main.dart` | `MySettingsScreen` | Profile, Dark Mode, My Points & Leaderboard | `GET /api/points/me/`, `GET /api/points/leaderboard/` |
| Upload / Audio / Video | `lib/main.dart` | `UploadNoteModal`, `_LectureAudioToNotesSheet`, `_LectureVideoToTranscriptSheet` | Upload notes, audio→notes, video→transcript, similarity | `POST /api/resources/`, `POST /api/ai/extract-upload/`, `POST /api/ai/video-to-audio/` |
| Notifications | `lib/main.dart` | `NotificationsBellButton`, `_NotificationsSheet` | Unread badge, list, mark read | `GET /api/notifications/`, `POST /api/notifications/read-all/` |
| Note Requests | `lib/main.dart` | `_NoteRequestsSheet`, `_RequestNotesDialog` | Browse, +1 vote, create, close/reopen | `GET/POST /api/note-requests/`, `POST /api/note-requests/<id>/vote/` |
| AI Hub | `lib/features/ai/presentation/ai_hub_screen.dart` | `AIHubScreen` | Tutor, Ask This Course, Quizzes, Viva, Planner, Helpdesk | `/api/ai/courses/<code >/retrieve/`, `/api/ai/viva/sessions/`, `/api/ai/tutor/sessions/` |
| Viewer & Explain | `lib/features/viewer/presentation/screens/viewer_screen.dart` | `ViewerScreen`, `_ExplainBottomSheet` | View PDF/image/text, Explain at My Level | `GET /api/ai/resources/<id>/content/` |
| Admin AI Panel | `lib/features/ai/presentation/admin_ai_panel.dart` | `AdminAIPanel` | Moderation triage, Catalog audit, Weak-Topic Report | `/api/ai/admin/weak-topics/`, `/api/ai/admin/moderation-context/` |

## 3. How to Find Things
Search these tags in VS Code / your editor:
- `@screen Settings` → jumps to `MySettingsScreen`
- `@screen Dashboard` → jumps to `VaultHomeScreen`
- `@screen Upload` → jumps to `UploadNoteModal`
- `@color Theme` → jumps to `VaultColors` in `lib/core/app_core.dart`
- `@endpoint` → jumps to backend API endpoints
- `@limit` → jumps to quotas and upload limits

## 4. Where Colors and Theme Live
- Global palette: `VaultColors` in `lib/core/app_core.dart` (`terracotta`, `forestGreen`, `amberOrange`, `cream`, `creamCard`, `darkBackground`, `darkCard`, `darkBorder`, `mutedText`).
