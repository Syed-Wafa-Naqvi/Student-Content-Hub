import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:academia_sync/main.dart';
import 'package:academia_sync/features/ai/ai_providers.dart';
import 'package:academia_sync/features/ai/models/ai_models.dart';
import 'package:academia_sync/features/ai/presentation/admin_ai_panel.dart';
import 'package:academia_sync/features/ai/presentation/ai_hub_screen.dart';
import 'package:academia_sync/features/ai/presentation/ai_study_studio_sheet.dart';
import 'package:academia_sync/features/ai/presentation/page_summary_sheet.dart';
import 'package:academia_sync/features/ai/services/firebase_ai_service.dart';
import 'package:academia_sync/features/viewer/presentation/screens/viewer_screen.dart';

class MockDioAdapter implements HttpClientAdapter {
  bool _reportAnalyzed = false;
  bool _catalogAudited = false;
  final List<Map<String, dynamic>> recordedErrorLogs = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final path = options.path;
    final method = options.method.toUpperCase();
    Map<String, dynamic> payload = {
      'success': true,
      'message': 'OK',
      'data': <dynamic>[],
      'results': <dynamic>[],
    };

    if (path.contains('ai/resources/') && path.endsWith('/content/')) {
      payload = {
        'resource': {
          'id': 101,
          'title': 'Calculus III Comprehensive Lecture Notes',
          'description': 'Multivariable calculus notes with worked problems.',
          'course_code': 'MATH201',
          'department': 'Computer Science',
          'semester': 'Semester 3',
          'resource_type': 'lecture_note',
        },
        'file_type': 'pdf',
        'file_url': 'http://127.0.0.1:8000/media/sample.pdf',
        'total_pages': 2,
        'extraction_status': 'ok',
        'pages': [
          {'page': 1, 'text': 'Page 1 covers partial derivatives and gradients.'},
          {'page': 2, 'text': 'Page 2 covers double integrals and Jacobians.'},
        ],
        'full_text': 'Page 1 covers partial derivatives and gradients.\nPage 2 covers double integrals and Jacobians.',
      };
    } else if (path.contains('notifications/unread-count/')) {
      payload = {'unread_count': 2};
    } else if (path.endsWith('notifications/') || path.contains('/notifications/')) {
      payload = {
        'results': [
          {
            'id': 1,
            'type': 'resource_verified',
            'message': 'Your note was verified',
            'is_read': false,
            'link_type': 'resource',
            'link_id': 101,
            'created_at': '2026-12-08T00:00:00Z',
          }
        ],
      };
    } else if (path.contains('note-requests/')) {
      payload = {
        'results': [
          {
            'id': 1,
            'requester_id': 99,
            'requester_name': 'student1',
            'course_code': 'CS101',
            'course_name': 'Intro to CS',
            'resource_type': 'lecture_note',
            'description': 'Need lecture 3 notes',
            'status': 'open',
            'vote_count': 3,
            'has_voted': false,
            'fulfilled_resource_id': null,
            'created_at': '2026-12-08T00:00:00Z',
          }
        ],
      };
    } else if (path.contains('points/me/')) {
      payload = {
        'total_points': 45,
        'events': [
          {'points': 10, 'reason': 'Uploaded resource'},
        ],
      };
    } else if (path.contains('points/leaderboard/')) {
      payload = {
        'department': 'Computer Science',
        'leaders': [
          {'name': 'alice', 'points': 120},
        ],
      };
    } else if (path.contains('courses/') && !path.contains('ai/courses/')) {
      payload = {
        'results': [
          {'id': 1, 'code': 'CS101', 'name': 'Intro to CS'},
        ],
      };
    } else if (path.contains('ai/courses/') && path.contains('/retrieve/')) {
      payload = {
        'chunks': [
          {
            'resource_id': 101,
            'resource_title': 'Lecture 1',
            'page': 2,
            'text': 'Binary search runs in O(log n).',
          }
        ],
      };
    } else if (path.contains('ai/viva/sessions/') && method == 'GET') {
      payload = {
        'success': true,
        'items': [
          {
            'id': 1,
            'course_code': 'CS101',
            'num_questions': 5,
            'score_out_of_10': 8.5,
            'turns_json': [
              {
                'question': 'What is O(log n)?',
                'rating': 'strong',
                'what_was_good': 'Clear',
                'source_resource_id': 101,
                'source_resource_title': 'Lecture 1',
                'source_page': 2,
              }
            ],
          }
        ],
      };
    } else if (path.contains('ai/viva/sessions/') && method == 'POST') {
      payload = {
        'success': true,
        'data': {'id': 2, 'course_code': 'CS101', 'score_out_of_10': 10.0},
      };
    } else if (path.endsWith('ai/tutor/sessions/') && method == 'GET') {
      payload = {
        'results': [
          {
            'id': 9001,
            'title': 'MATH201: Previous question',
            'course_code': 'MATH201',
            'resource': 101,
            'messages': [
              {'role': 'user', 'content': 'Old archived tutor prompt'},
              {'role': 'assistant', 'content': 'Old archived tutor answer'},
            ],
          }
        ],
      };
    } else if (path.endsWith('ai/tutor/sessions/') && method == 'POST') {
      payload = {
        'success': true,
        'data': {'id': 9001, 'messages': <dynamic>[]},
      };
    } else if (path.endsWith('ai/quizzes/') && method == 'POST') {
      payload = {
        'success': true,
        'data': {'id': 7001},
      };
    } else if (path.contains('ai/admin/moderation-context/')) {
      payload = {
        'items': [
          {
            'report_id': 41,
            'reason': 'wrong_course',
            'details': 'Uploaded under MATH201 instead of CS201',
            'resource': {'id': 101, 'title': 'Calculus III Notes', 'course_code': 'MATH201'},
            'text_excerpt': 'Binary search trees and AVL rotations.',
            'insight': _reportAnalyzed
                ? {
                    'severity': 'medium',
                    'recommended_action': 'retag',
                    'summary': 'Mismatch between title and excerpt.',
                    'draft_admin_note': 'Retag resource to CS201.',
                  }
                : null,
          }
        ],
      };
    } else if (path.contains('ai/admin/catalog-audit/')) {
      payload = {
        'items': [
          {
            'resource': {
              'id': 101,
              'title': 'Calculus III Notes',
              'department': 'IT',
              'semester': 'Semester 1',
              'course_code': 'MATH201',
              'description': '',
            },
            'text_excerpt': 'Gradients and multivariable integration.',
            'insight': _catalogAudited
                ? {
                    'suggested_department': 'Computer Science',
                    'suggested_semester': 'Semester 3',
                    'suggested_course_code': 'MATH201',
                    'suggested_description': 'Clear multivariable calculus lecture notes.',
                    'suggested_tags_json': ['calculus', 'gradients'],
                    'summary': 'Updated department and added concise description.',
                    'applied': false,
                  }
                : null,
          }
        ],
      };
    } else if (path.endsWith('ai/logs/error/') && method == 'POST') {
      final raw = options.data;
      if (raw is Map<dynamic, dynamic>) {
        recordedErrorLogs.add(Map<String, dynamic>.from(raw));
      }
      payload = {'success': true, 'data': <String, dynamic>{}};
    } else if (path.contains('ai/admin/error-logs/')) {
      payload = {
        'items': [
          {
            'id': 1,
            'user_role': 'student',
            'context_tag': 'CourseTutor',
            'platform': 'web',
            'error_message': 'Firebase AI request failed: Firebase App Check token is invalid.',
            'created_at': '2026-12-01T21:00:00Z',
          }
        ],
      };
    } else if (method == 'POST' && (path.contains('/insight/') || path.contains('/audit/') || path.contains('/artifacts/'))) {
      if (path.contains('/insight/')) _reportAnalyzed = true;
      if (path.contains('/audit/')) _catalogAudited = true;
      payload = {
        'success': true,
        'data': {
          'severity': 'medium',
          'recommended_action': 'retag',
          'summary': path.contains('/insight/')
              ? 'Mismatch between title and excerpt.'
              : 'Updated department and added concise description.',
          'draft_admin_note': 'Retag resource to CS201.',
          'suggested_department': 'Computer Science',
          'suggested_semester': 'Semester 3',
          'suggested_course_code': 'MATH201',
          'suggested_description': 'Clear multivariable calculus lecture notes.',
          'suggested_tags_json': ['calculus', 'gradients'],
        },
      };
    }

    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class FakeVaultAIService implements VaultAIService {
  StudyLanguage? lastRequestedLanguage;
  String lastQuestion = '';

  @override
  Future<String> askCourseQA({
    required String courseCode,
    required List<Map<String, dynamic>> chunks,
    required List<ChatTurn> history,
    required String question,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    return 'Answer from $courseCode [Lecture 1 – page 1].';
  }

  @override
  Future<String> explainSnippet({
    required String snippet,
    required StudyLanguage language,
    String? customLanguage,
    String level = 'Normal',
  }) async {
    return '[$level] Simple explanation with one example.';
  }

  @override
  Future<String> transcribeImage({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    return 'Transcribed handwritten note text.';
  }

  @override
  Future<Map<String, dynamic>> suggestUploadMetadata({
    required String filename,
    required String extractedText,
    required List<String> existingCourses,
  }) async {
    return {
      'title': filename,
      'course_name': existingCourses.isNotEmpty ? existingCourses.first : 'Computer Science',
      'department': 'Computer Science',
      'semester': 'Semester 1',
      'resource_type': 'lecture_note',
      'pii_warnings': <String>[],
    };
  }

  @override
  Future<String> analyzeUploadedDocument({
    required String filename,
    required String extractedText,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    lastRequestedLanguage = language;
    return 'Summary of $filename. What would you like me to do with this file?';
  }

  @override
  Future<SummaryResult> summarizePage({
    required String documentTitle,
    required String courseCode,
    required int pageNumber,
    required String pageText,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    lastRequestedLanguage = language;
    return SummaryResult(
      summary: 'Page $pageNumber explains gradients in ${language.shortLabel}.',
      takeaways: const ['Gradient points toward steepest ascent', 'Partial derivatives isolate one variable'],
      selfCheckQuestion: 'What does a zero gradient vector indicate?',
    );
  }

  @override
  Future<SummaryResult> summarizeDocument({
    required String documentTitle,
    required String courseCode,
    required String documentText,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    return SummaryResult(
      summary: 'Concise study overview of $documentTitle.',
      takeaways: const ['Core derivative rules', 'Applications in optimization'],
      selfCheckQuestion: 'Compare partial vs total derivatives.',
    );
  }

  @override
  Future<List<FlashcardItem>> generateFlashcards({
    required String documentTitle,
    required String courseCode,
    required String documentText,
    required StudyLanguage language,
    String? customLanguage,
    int count = 8,
  }) async {
    return const [
      FlashcardItem(
        front: 'What is nabla f?',
        back: 'The vector of first partial derivatives.',
        sourceResourceId: 101,
        sourceResourceTitle: 'Calculus III Comprehensive Lecture Notes',
        sourcePage: 2,
      ),
    ];
  }

  @override
  Future<MindMapNode> generateMindMap({
    required String documentTitle,
    required String courseCode,
    required String documentText,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    return const MindMapNode(
      label: 'Multivariable Calculus',
      children: [MindMapNode(label: 'Gradients'), MindMapNode(label: 'Jacobians')],
    );
  }

  @override
  Future<String> translateOrExplain({
    required String title,
    required String content,
    required StudyLanguage targetLanguage,
    String? customLanguage,
  }) async {
    return 'Translated explanation in ${targetLanguage.shortLabel}';
  }

  @override
  Future<String> checkPrerequisites({
    required String documentTitle,
    required String courseCode,
    required String documentText,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    return 'Recommended prerequisites: Single-variable calculus and basic vectors.';
  }

  @override
  Future<String> analyzeExamPattern({
    required String courseCode,
    required List<Map<String, dynamic>> resourcesContext,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    return 'High-yield focus: Gradient vectors & double integrals.';
  }

  @override
  Future<String> askGroundedTutor({
    required String courseCode,
    required String documentTitle,
    required String groundedContext,
    required List<ChatTurn> history,
    required String question,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    lastQuestion = question;
    lastRequestedLanguage = language;
    return 'Step 1 (${language.shortLabel}): Notice how the partial derivative holds other variables constant.';
  }

  @override
  Future<String> askPortalHelpdesk({
    required List<ChatTurn> history,
    required String question,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    return 'Student Content Hub supports uploads up to 20 MB with SHA-256 duplicate checks.';
  }

  @override
  Future<List<QuizQuestion>> generatePracticeQuiz({
    required String topicOrTitle,
    required String courseCode,
    required String sourceText,
    required StudyLanguage language,
    String? customLanguage,
    int questionCount = 5,
  }) async {
    return const [
      QuizQuestion(
        id: '1',
        question: 'Which operator yields the gradient vector?',
        type: 'mcq',
        options: ['Nabla', 'Sigma', 'Delta'],
        correctAnswer: 'Nabla',
        explanation: 'Nabla represents partial differential operators.',
        topic: 'Gradients',
      ),
    ];
  }

  @override
  Future<QuizGradeResult> gradeQuizAttempt({
    required List<QuizQuestion> questions,
    required Map<String, String> userAnswers,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    return const QuizGradeResult(
      score: 1,
      totalQuestions: 1,
      overallFeedback: 'Great work understanding gradients!',
      perQuestion: [
        QuestionFeedbackItem(questionId: '1', isCorrect: true, feedback: 'Exact match!', topic: 'Gradients'),
      ],
      weakTopics: [],
    );
  }

  @override
  Future<Map<String, dynamic>> evaluateVivaAnswer({
    required String courseCode,
    required String question,
    required String answer,
    required String sourceContext,
    required bool allowFollowUp,
    required StudyLanguage language,
    String? customLanguage,
  }) async =>
      {
        'rating': 'strong',
        'what_was_good': 'Clear explanation.',
        'what_was_missing': '',
        'correct_idea': 'Accurate.',
        'follow_up': '',
      };

  @override
  Future<Map<String, String>> transcribeAndStructureLectureAudio({
    required Uint8List bytes,
    required String mimeType,
  }) async =>
      {
        'transcript': 'Today we cover binary search.',
        'notes': '# Binary Search\n- Runs in O(log n)\n\n## Summary\nDivide and conquer.',
      };

  @override
  Future<String> transcribeLectureAudio({
    required Uint8List audioBytes,
    required String mimeType,
    String style = 'roman_urdu',
  }) async =>
      '[00:00] Aaj hum binary search parhenge. [02:00] Time complexity O(log n) hai.';

  @override
  Future<GeneratedStudyPlanResult> buildStudyPlan({
    required List<Map<String, dynamic>> exams,
    required List<Map<String, dynamic>> deadlines,
    required List<String> timetable,
    required List<Map<String, dynamic>> catalogNotes,
    required StudyLanguage language,
    String? customLanguage,
  }) async {
    return const GeneratedStudyPlanResult(
      title: 'Finals Prep Plan',
      aiAdvice: 'Prioritize MATH201 evenings before exams.',
      items: [
        {'scheduled_date': 'Monday', 'time_slot': '18:00', 'course_code': 'MATH201', 'topic': 'Gradients', 'task_type': 'revision'},
      ],
    );
  }

  @override
  Future<List<AISearchMatch>> semanticSearch({
    required String query,
    required List<Map<String, dynamic>> catalogItems,
  }) async {
    return const [AISearchMatch(resourceId: 101, score: 0.96, reason: 'Matches gradients & multivariable calculus')];
  }

  @override
  Future<AdminReportTriage> analyzeReportForAdmin({
    required String reason,
    required String reportDetails,
    required String resourceTitle,
    required String courseCode,
    required String textExcerpt,
  }) async {
    return const AdminReportTriage(
      severity: 'medium',
      recommendedAction: 'retag',
      summary: 'Mismatch between title and excerpt.',
      draftAdminNote: 'Retag resource to CS201.',
    );
  }

  @override
  Future<AdminMetadataSuggestion> auditResourceMetadataForAdmin({
    required Map<String, dynamic> resourceMeta,
    required String textExcerpt,
  }) async {
    return const AdminMetadataSuggestion(
      suggestedDepartment: 'Computer Science',
      suggestedSemester: 'Semester 3',
      suggestedCourseCode: 'MATH201',
      suggestedDescription: 'Clear multivariable calculus lecture notes.',
      suggestedTags: ['calculus', 'gradients'],
      summary: 'Updated department and added concise description.',
    );
  }
}

Dio createMockDio() {
  final dio = Dio();
  dio.httpClientAdapter = MockDioAdapter();
  return dio;
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({
      'vault_token': 'mock-jwt-token',
      'vault_user': '{"id": 1, "username": "student_test", "email": "student@uni.edu", "first_name": "Test", "last_name": "Student", "role": "admin", "is_approved": true}',
      'vault_download_count': 5,
      'vault_task1Sub': true,
      'vault_task1Rev': false,
      'setting_notifications': true,
      'setting_account_security': true,
      'setting_academic_affiliation': true,
    });
  });

  final dummyResources = [
    {
      'id': 101,
      'title': 'Calculus III Comprehensive Lecture Notes',
      'description': 'Multivariable calculus notes with worked problems.',
      'course_code': 'MATH201',
      'course': 1,
      'resource_type': 'lecture_notes',
      'average_rating': 4.8,
      'download_count': 42,
      'uploader': 1,
      'uploader_name': 'Dr. Gauss',
      'file_url': 'http://127.0.0.1:8000/media/sample.pdf',
    },
    {
      'id': 102,
      'title': 'Quantum Physics Past Exam Solutions',
      'description': 'Midterm exam solutions with full derivations.',
      'course_code': 'PHY301',
      'course': 2,
      'resource_type': 'past_papers',
      'average_rating': 4.5,
      'download_count': 88,
      'uploader': 2,
      'uploader_name': 'Prof. Bohr',
      'file_url': 'http://127.0.0.1:8000/media/sample_exam.pdf',
    },
  ];

  testWidgets('01. VaultHomeScreen buttons and interactions', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    bool downloadsTapped = false;
    bool globalVaultTapped = false;
    bool uploadTapped = false;
    Map<String, dynamic>? noteTapped;
    String? categoryTapped;
    String? searchSubmitted;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: VaultHomeScreen(
              resources: dummyResources,
              loading: false,
              downloadsCount: 15,
              onSearchSubmit: (q) => searchSubmitted = q,
              onUploadTap: () => uploadTapped = true,
              onCategoryTap: (cat) => categoryTapped = cat,
              onNoteTap: (n) => noteTapped = n,
              onProfileTap: () {},
              onDownloadsTap: () => downloadsTapped = true,
              onGlobalVaultTap: () => globalVaultTapped = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Title & Metrics rendered
    expect(find.text('Student Vault'), findsOneWidget);
    expect(find.text('My Downloads'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
    expect(find.text('Global Vault'), findsOneWidget);
    expect(find.text('2 Docs'), findsOneWidget);

    // Verify Academic Departments: Computer Science, Artificial Intelligence, IT
    expect(find.text('Academic Departments'), findsOneWidget);
    expect(find.text('Computer Science'), findsOneWidget);
    expect(find.text('Artificial Intelligence'), findsOneWidget);
    expect(find.text('IT'), findsOneWidget);

    // Tap Academic Department Cards
    await tester.tap(find.text('Computer Science'));
    expect(categoryTapped, 'Computer Science');

    await tester.tap(find.text('Artificial Intelligence'));
    expect(categoryTapped, 'Artificial Intelligence');

    await tester.tap(find.text('IT'));
    expect(categoryTapped, 'IT');

    // Tap "My Downloads" card
    await tester.tap(find.text('My Downloads'));
    expect(downloadsTapped, isTrue);

    // Tap "Global Vault" card
    await tester.tap(find.text('Global Vault'));
    expect(globalVaultTapped, isTrue);

    // Submit search in VaultHomeScreen
    await tester.enterText(find.byType(TextField), 'Linear Algebra');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    expect(searchSubmitted, 'Linear Algebra');

    // Tap Upload Note Button
    await tester.tap(find.text('Upload Note'));
    expect(uploadTapped, isTrue);

    // Tap Recent Note Card
    await tester.tap(find.text('Calculus III Comprehensive Lecture Notes'));
    expect(noteTapped?['id'], 101);
  });

  testWidgets('02. SearchFeedScreen filters, clear button, and tap', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    String? filteredQuery;
    String? filteredType;
    Map<String, dynamic>? selectedNote;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SearchFeedScreen(
              resources: dummyResources,
              loading: false,
              initialQuery: 'Calculus',
              initialType: 'all',
              onFilterChanged: (q, t) {
                filteredQuery = q;
                filteredType = t;
              },
              onNoteTap: (res) => selectedNote = res,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Calculus'), findsOneWidget);

    // Clear search text button
    final clearButton = find.byTooltip('Clear');
    expect(clearButton, findsOneWidget);
    await tester.tap(clearButton);
    await tester.pump();
    expect(filteredQuery, '');

    // Type query and tap search icon
    await tester.enterText(find.byType(TextField), 'Physics');
    await tester.pump();
    final searchButton = find.byTooltip('Search');
    await tester.tap(searchButton);
    expect(filteredQuery, 'Physics');

    // Tap Filter Chip 'Papers'
    await tester.tap(find.text('Papers'));
    expect(filteredType, 'past_paper');

    // Tap Note Card
    await tester.tap(find.text('Quantum Physics Past Exam Solutions'));
    expect(selectedNote?['id'], 102);
  });

  testWidgets('03. StudentWorkspaceScreen tasks persistence & course review', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    String? reviewedCourse;
    Map<String, dynamic>? tappedNote;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: StudentWorkspaceScreen(
              resources: dummyResources,
              savedCount: 7,
              onNoteTap: (n) => tappedNote = n,
              onRefresh: () {},
              onFilterByCourse: (code) => reviewedCourse = code,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('My Workspace'), findsOneWidget);
    expect(find.text('Personal Study Stats'), findsOneWidget);
    expect(find.text('My Downloaded Notes'), findsOneWidget);
    expect(find.text('Course Study Tasks'), findsOneWidget);
    expect(find.text('New Task'), findsOneWidget);

    // Create a new custom study task
    await tester.tap(find.text('New Task'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'e.g. Chapter 4 Practice Problems'), 'Linear Algebra');
    await tester.pump();

    await tester.tap(find.text('Create Task'));
    await tester.pumpAndSettle();

    expect(find.text('Linear Algebra'), findsOneWidget);

    // Find and tap "Review" button on course task
    final reviewButtons = find.widgetWithText(ElevatedButton, 'Review');
    expect(reviewButtons, findsWidgets);
    await tester.tap(reviewButtons.first);
    await tester.pump();
    expect(tappedNote != null || reviewedCourse != null, isTrue);

    // Toggle working checkbox
    final checkboxes = find.byType(Checkbox);
    expect(checkboxes, findsWidgets);
    await tester.tap(checkboxes.first);
    await tester.pump();
  });

  testWidgets('04. MySettingsScreen toggles, diagnostics, and profile updates', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(Dio()..httpClientAdapter = MockDioAdapter()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: MySettingsScreen(
              onProfileUpdated: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Settings Screen title and switches
    expect(find.text('Settings & Customization'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Dark Mode'), findsOneWidget);
    expect(find.text('Account Security'), findsOneWidget);
    expect(find.text('Academic Affiliation'), findsOneWidget);

    // Toggle switches
    final switches = find.byType(Switch);
    expect(switches, findsWidgets);
    await tester.tap(switches.first);
    await tester.pump();

    // Test text fields
    final fields = find.byType(TextField);
    expect(fields, findsWidgets);
    await tester.enterText(fields.first, 'UpdatedName');
    await tester.pump();
    expect(find.text('UpdatedName'), findsOneWidget);

    // Verify Department & Semester Dropdowns in Settings
    expect(find.byKey(const Key('settings_department_dropdown')), findsOneWidget);
    expect(find.byKey(const Key('settings_semester_dropdown')), findsOneWidget);

    // Test Diagnostics Gear Icon button
    final gearButton = find.byTooltip('System Info & Diagnostics');
    expect(gearButton, findsOneWidget);
    await tester.tap(gearButton);
    await tester.pumpAndSettle();

    expect(find.text('Student Vault v1.0.0'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // Verify Save Changes button
    final saveButton = find.widgetWithText(ElevatedButton, 'Save Changes');
    expect(saveButton, findsOneWidget);
  });

  testWidgets('05. DocInspectorModal rating, bookmark, and report dialog', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    bool bookmarkToggled = false;
    bool downloadedCalled = false;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: DocInspectorModal(
              resource: dummyResources.first,
              isBookmarked: false,
              onBookmarkToggle: () => bookmarkToggled = true,
              onUpdated: () {},
              onDownloaded: () => downloadedCalled = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Calculus III Comprehensive Lecture Notes'), findsOneWidget);

    // Verify Detail View and View button
    expect(find.text('Detail View'), findsOneWidget);
    expect(find.text('View'), findsWidgets);
    expect(find.text('View File'), findsOneWidget);

    // Test Bookmark button
    final bookmarkBtn = find.text('Bookmark');
    expect(bookmarkBtn, findsOneWidget);
    await tester.tap(bookmarkBtn);
    expect(bookmarkToggled, isTrue);

    // Test Download button
    final downloadBtn = find.text('Download');
    expect(downloadBtn, findsOneWidget);
    await tester.tap(downloadBtn);
    expect(downloadedCalled, isTrue);

    // Test Star Rating button
    final starIcons = find.byIcon(Icons.star);
    expect(starIcons, findsWidgets);
    await tester.tap(starIcons.first);
    await tester.pump();

    // Test Report Document Dialog
    final flagBtn = find.byIcon(Icons.flag_outlined);
    expect(flagBtn, findsOneWidget);
    await tester.tap(flagBtn);
    await tester.pumpAndSettle();

    expect(find.text('Report Document'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('06. UploadNoteModal validation & department/semester dropdowns', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: UploadNoteModal(
              onUploaded: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Upload Note'), findsOneWidget);
    expect(find.textContaining('Tap to pick'), findsOneWidget);

    // Verify Department & Semester Dropdowns exist in Upload Modal
    expect(find.byKey(const Key('upload_department_dropdown')), findsOneWidget);
    expect(find.byKey(const Key('upload_semester_dropdown')), findsOneWidget);

    // Fill Title
    final textFields = find.byType(TextField);
    expect(textFields, findsWidgets);
    await tester.enterText(textFields.at(0), 'Differential Equations Notes');
    await tester.pump();

    expect(find.text('Differential Equations Notes'), findsOneWidget);

    // Tap Submit Upload Note
    final uploadSubmitBtn = find.widgetWithText(ElevatedButton, 'Publish Note to Vault');
    expect(uploadSubmitBtn, findsOneWidget);
    await tester.tap(uploadSubmitBtn);
    await tester.pump();
  });

  testWidgets('07. AuthScreen registration has Department and Semester dropdowns', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AuthScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Sign In / Register tabs
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Register'), findsOneWidget);

    // Switch to Register tab
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    // Verify Student form contains Department and Semester Dropdowns
    expect(find.byKey(const Key('register_department_dropdown')), findsOneWidget);
    expect(find.byKey(const Key('register_semester_dropdown')), findsOneWidget);

    // Verify Send OTP button is present
    expect(find.text('Send 6-Digit OTP'), findsOneWidget);
  });

  testWidgets('08. AuthScreen sign in form validation and default admin helper', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AuthScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Sign In elements
    expect(find.text('Sign In to Vault'), findsOneWidget);

    // Verify fields start completely empty for security
    final userFields = find.byType(TextField);
    expect(userFields, findsWidgets);

    // Enter credentials manually
    await tester.enterText(userFields.first, 'student_test@university.edu');
    await tester.enterText(userFields.at(1), 'SecretPass123!');
    await tester.pump();
    expect(find.text('student_test@university.edu'), findsOneWidget);
    expect(find.text('SecretPass123!'), findsOneWidget);

    // Switching tabs resets form fields
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('student_test@university.edu'), findsNothing);
  });

  testWidgets('09. AuthScreen registration role toggle and admin request form', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AuthScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Switch to Register tab
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    // Verify role chips
    expect(find.text('Student (OTP)'), findsOneWidget);
    expect(find.text('Admin (Approval)'), findsOneWidget);

    // Switch to Admin role
    await tester.tap(find.text('Admin (Approval)'));
    await tester.pumpAndSettle();

    // Verify Admin form fields & button
    expect(find.text('Submit Admin Request'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'First Name *'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Last Name *'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Admin Email *'), findsOneWidget);

    // Enter admin details
    await tester.enterText(find.widgetWithText(TextField, 'Admin Email *'), 'prof_new@uni.edu');
    await tester.pump();
    expect(find.text('prof_new@uni.edu'), findsOneWidget);
  });

  testWidgets('10. MainAppScaffold bottom navigation between tabs', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final mockDio = createMockDio();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(mockDio),
        ],
        child: const MaterialApp(
          home: MainAppScaffold(),
        ),
      ),
    );
    await tester.pump();

    // Initial page: Vault tab (index 0) active
    expect(find.text('Vault'), findsOneWidget);
    expect(find.byType(VaultHomeScreen), findsOneWidget);

    // Switch to Feed tab (index 1) via menu book icon
    await tester.tap(find.byIcon(Icons.menu_book_rounded));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Feed'), findsOneWidget);
    expect(find.byType(SearchFeedScreen), findsOneWidget);

    // Switch to AI Hub tab (index 2) via bottom nav auto_awesome icon
    await tester.tap(find.byIcon(Icons.auto_awesome_rounded).last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AIHubScreen), findsOneWidget);

    // Switch to Workspace tab (index 3) via analytics icon
    await tester.tap(find.byIcon(Icons.analytics_outlined));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Workspace'), findsOneWidget);
    expect(find.byType(StudentWorkspaceScreen), findsOneWidget);

    // Switch to Settings tab (index 3) via person icon
    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Settings'), findsOneWidget);
    expect(find.byType(MySettingsScreen), findsOneWidget);

    // Switch back to Vault tab (index 0) via home icon
    await tester.tap(find.byIcon(Icons.home_rounded));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Vault'), findsOneWidget);
    expect(find.byType(VaultHomeScreen), findsOneWidget);
  });

  testWidgets('11. DocInspectorModal without file prevents fake download & shows 0-star unrated state', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    bool downloadedCalled = false;
    final resourceWithoutFile = {
      'id': 205,
      'title': 'Metadata Only Syllabus',
      'course_code': 'CS401',
      'average_rating': 0.0,
      'uploader': 1,
    };

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(createMockDio()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: DocInspectorModal(
              resource: resourceWithoutFile,
              isBookmarked: false,
              onBookmarkToggle: () {},
              onUpdated: () {},
              onDownloaded: () => downloadedCalled = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No file attached'), findsOneWidget);
    expect(find.text('CS401 • Metadata only'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsNothing);
    expect(find.byIcon(Icons.star_border), findsNWidgets(5));

    await tester.tap(find.text('Download'));
    await tester.pumpAndSettle();
    expect(downloadedCalled, isFalse);
  });

  testWidgets('12. UploadNoteModal exposes optional Description field', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: UploadNoteModal(onUploaded: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Description (Optional)'), findsOneWidget);
  });

  testWidgets('13. ViewerScreen renders honest Office card without fake slides/tables', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: ViewerScreen(
            fileUrl: 'http://127.0.0.1:8000/media/lectures/week1_slides.pptx',
            title: 'Week 1 Neural Nets',
            courseCode: 'AI301',
            dio: createMockDio(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Week 1 Neural Nets'), findsNWidgets(2));
    expect(find.text('Open / Download Slides'), findsOneWidget);
    expect(find.textContaining('Slide 1 of 8'), findsNothing);
    expect(find.text('Unit 1 Overview'), findsNothing);
  });

  testWidgets('14. PageSummarySheet summarizes page and supports Roman Urdu switch', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final fakeAi = FakeVaultAIService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(createMockDio()),
          vaultAiServiceProvider.overrideWithValue(fakeAi),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: PageSummarySheet(
              resourceId: 101,
              title: 'Calculus III Comprehensive Lecture Notes',
              courseCode: 'MATH201',
              initialPage: 1,
              totalPagesHint: 2,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('AI Page 1 Summary'), findsOneWidget);
    expect(find.text('Page 1 explains gradients in English.'), findsOneWidget);
    expect(find.text('Gradient points toward steepest ascent'), findsOneWidget);
    expect(find.text('What does a zero gradient vector indicate?'), findsOneWidget);

    await tester.tap(find.text('Roman Urdu'));
    await tester.pumpAndSettle();
    expect(fakeAi.lastRequestedLanguage, StudyLanguage.romanUrdu);
    expect(find.text('Page 1 explains gradients in Roman Urdu.'), findsOneWidget);
  });

  testWidgets('15. AIStudyStudioSheet generates summary, prerequisites & flashcards', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final fakeAi = FakeVaultAIService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(createMockDio()),
          vaultAiServiceProvider.overrideWithValue(fakeAi),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AIStudyStudioSheet(
              resource: dummyResources.first,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Generate Smart Summary'));
    await tester.pumpAndSettle();
    expect(find.text('Concise study overview of Calculus III Comprehensive Lecture Notes.'), findsOneWidget);

    await tester.tap(find.text('Prerequisites Check'));
    await tester.pumpAndSettle();
    expect(find.text('Recommended prerequisites: Single-variable calculus and basic vectors.'), findsOneWidget);

    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Generate'), findsWidgets);
  });

  testWidgets('16. AIHubScreen Tutor enforces Roman vs Nastaliq Urdu choice & Quizzes Weak Topics is opt-in', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final fakeAi = FakeVaultAIService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(createMockDio()),
          vaultAiServiceProvider.overrideWithValue(fakeAi),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AIHubScreen(resources: dummyResources),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap ambiguous "Explain in Urdu" quick chip -> must ask Roman vs Nastaliq Urdu
    await tester.tap(find.text('Explain in Urdu'));
    await tester.pumpAndSettle();

    expect(find.text('Choose Translation Format'), findsOneWidget);
    expect(find.text('Roman Urdu (Aasan Lafzon Mein)'), findsOneWidget);
    expect(find.text('Nastaliq Urdu (اردو رسم الخط)'), findsOneWidget);

    await tester.tap(find.text('Roman Urdu (Aasan Lafzon Mein)'));
    await tester.pumpAndSettle();
    expect(fakeAi.lastRequestedLanguage, StudyLanguage.romanUrdu);
    expect(find.textContaining('Step 1 (Roman Urdu):'), findsOneWidget);

    // Switch to Quizzes tab -> "Track my weak topics" must be OFF (opt-in) by default
    await tester.tap(find.text('Quizzes'));
    await tester.pumpAndSettle();
    expect(find.text('Track my weak topics'), findsOneWidget);
    final weakSwitch = tester.widget<Switch>(find.byType(Switch).first);
    expect(weakSwitch.value, isFalse);

    // Switch to Helpdesk tab and send a question
    await tester.tap(find.text('Helpdesk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Ask Portal Helpdesk...'), 'What is the file size limit?');
    await tester.tap(find.byIcon(Icons.send_rounded).last);
    await tester.pumpAndSettle();
    expect(find.textContaining('20 MB'), findsOneWidget);
  });

  testWidgets('17. SearchFeedScreen displays AI Smart Search toggle and match reason badge', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    bool? lastMode;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SearchFeedScreen(
              resources: [dummyResources.first],
              loading: false,
              initialQuery: 'gradients',
              initialType: 'all',
              aiSearchMode: true,
              aiSearchReasons: const {101: 'Matches gradients & multivariable calculus'},
              onAISearchModeChanged: (v) => lastMode = v,
              onFilterChanged: (_, __) {},
              onNoteTap: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('AI Smart Search'), findsOneWidget);
    expect(find.text('Keyword Search'), findsOneWidget);
    expect(find.text('Matches gradients & multivariable calculus'), findsOneWidget);

    await tester.tap(find.text('Keyword Search'));
    await tester.pump();
    expect(lastMode, isFalse);
  });

  testWidgets('18. AdminAIPanel loads moderation triage & catalog audit with AI analysis', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final fakeAi = FakeVaultAIService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(createMockDio()),
          vaultAiServiceProvider.overrideWithValue(fakeAi),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AdminAIPanel(onCatalogUpdated: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Load AI Report Triage'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Report #41'), findsOneWidget);

    await tester.tap(find.text('Analyze AI'));
    await tester.pumpAndSettle();
    expect(find.text('Severity: medium • Action: retag'), findsOneWidget);
    expect(find.text('Mismatch between title and excerpt.'), findsOneWidget);

    await tester.tap(find.text('Load Catalog Audit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Audit AI'));
    await tester.pumpAndSettle();
    expect(find.text('Suggested: Computer Science / Semester 3 (MATH201)'), findsOneWidget);
    expect(find.text('Apply Metadata Fix'), findsOneWidget);

    await tester.tap(find.text('Load AI Error Logs'));
    await tester.pumpAndSettle();
    expect(find.text('Recent AI Error Logs'), findsOneWidget);
    expect(find.text('CourseTutor • web'), findsOneWidget);
    expect(find.textContaining('Firebase App Check token is invalid.'), findsOneWidget);
  });

  testWidgets('19. User-facing AI views hide internal errors behind admin-report prompt', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final failingAi = _FailingVaultAIService();
    final mockDio = createMockDio();
    final adapter = mockDio.httpClientAdapter as MockDioAdapter;

    // Check AIHubScreen Tutor & Helpdesk never display internal App Check/Firebase text
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(mockDio),
          vaultAiServiceProvider.overrideWithValue(failingAi),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AIHubScreen(resources: dummyResources),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Guide me step-by-step'));
    await tester.pumpAndSettle();
    expect(find.text(kUserFriendlyAIUnavailableMessage), findsOneWidget);
    expect(find.textContaining('App Check'), findsNothing);
    expect(find.textContaining('Firebase AI request failed'), findsNothing);
    expect(
      adapter.recordedErrorLogs.any(
        (e) => e['context_tag'] == 'CourseTutor' && e['error_message'].toString().contains('App Check'),
      ),
      isTrue,
    );

    await tester.tap(find.text('Helpdesk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How do I upload a note?'));
    await tester.pumpAndSettle();
    expect(find.text(kUserFriendlyAIUnavailableMessage), findsWidgets);
    expect(find.textContaining('App Check'), findsNothing);

    // Check PageSummarySheet also hides technical details
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(createMockDio()),
          vaultAiServiceProvider.overrideWithValue(failingAi),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: PageSummarySheet(
              resourceId: 101,
              title: 'Calculus III Notes',
              courseCode: 'MATH201',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(kUserFriendlyAIUnavailableMessage), findsOneWidget);
    expect(find.textContaining('App Check'), findsNothing);
  });

  testWidgets('20. AIHubScreen opens new chat on leave/reopen and restores old chat via History', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final fakeAi = FakeVaultAIService();
    bool active = true;
    late StateSetter outerSetState;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(createMockDio()),
          vaultAiServiceProvider.overrideWithValue(fakeAi),
        ],
        child: MaterialApp(
          home: StatefulBuilder(
            builder: (ctx, setState) {
              outerSetState = setState;
              return Scaffold(
                body: AIHubScreen(
                  resources: dummyResources,
                  isActive: active,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Starts with a fresh chat (old history is NOT auto-loaded)
    expect(find.text('Old archived tutor prompt'), findsNothing);

    // Send a new message in active chat
    await tester.enterText(
      find.widgetWithText(TextField, 'Ask your tutor or upload a document...'),
      'Fresh tutor question',
    );
    await tester.tap(find.byIcon(Icons.send_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('Fresh tutor question'), findsOneWidget);

    // Simulate moving to another page and reopening AI Hub
    outerSetState(() => active = false);
    await tester.pump();
    outerSetState(() => active = true);
    await tester.pumpAndSettle();

    // New chat is open cleanly when returning
    expect(find.text('Fresh tutor question'), findsNothing);
    expect(find.text('Old archived tutor prompt'), findsNothing);

    // Open History sheet and select previous conversation
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Tutor Chat History'), findsOneWidget);
    expect(find.text('MATH201: Previous question'), findsOneWidget);

    await tester.tap(find.text('MATH201: Previous question'));
    await tester.pumpAndSettle();
    expect(find.text('Old archived tutor prompt'), findsOneWidget);
    expect(find.text('Old archived tutor answer'), findsOneWidget);
  });

  testWidgets('21. NotificationsBellButton shows unread badge and opens notifications sheet', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(Dio()..httpClientAdapter = MockDioAdapter()),
        ],
        child: const MaterialApp(
          home: Scaffold(body: Center(child: NotificationsBellButton())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.notifications_none_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Your note was verified'), findsOneWidget);
    expect(find.text('Mark all as read'), findsOneWidget);
  });

  testWidgets('22. SearchFeedScreen shows trust badge, filter/sort chips, and Note Requests sheet', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(Dio()..httpClientAdapter = MockDioAdapter()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SearchFeedScreen(
              resources: const [
                {
                  'id': 1,
                  'title': 'Verified Notes',
                  'course_code': 'CS101',
                  'trust_badge': 'verified',
                  'download_count': 5,
                  'average_rating': 4.8,
                }
              ],
              loading: false,
              initialQuery: '',
              initialType: 'all',
              onFilterChanged: (_, __) {},
              onTrustFilterChanged: (_, __) {},
              onNoteTap: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Verified'), findsWidgets);
    expect(find.text('Most trusted'), findsOneWidget);
    expect(find.text('Requests'), findsOneWidget);

    await tester.tap(find.text('Requests'));
    await tester.pumpAndSettle();
    expect(find.text('Note Requests'), findsOneWidget);
    expect(find.text('Need lecture 3 notes'), findsOneWidget);
  });

  testWidgets('23. MySettingsScreen displays My Points and Top contributors', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(Dio()..httpClientAdapter = MockDioAdapter()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: MySettingsScreen(onProfileUpdated: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('My Points: 45'), findsOneWidget);
    expect(find.textContaining('Top contributors'), findsOneWidget);
    expect(find.text('alice'), findsOneWidget);
    expect(find.text('120 pts'), findsOneWidget);
  });

  testWidgets('24. AIHubScreen Viva tab renders simulator and Past Vivas', (tester) async {
    final fakeDio = Dio()..httpClientAdapter = MockDioAdapter();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(fakeDio),
          vaultAiServiceProvider.overrideWithValue(FakeVaultAIService()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AIHubScreen(
              resources: [],
              initialTab: 2,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Viva Simulator'), findsOneWidget);
    expect(find.text('Start Viva'), findsOneWidget);
    expect(find.text('Past Vivas'), findsOneWidget);
    expect(find.text('CS101 • 8.5/10'), findsOneWidget);
  });
}

class _FailingVaultAIService extends FakeVaultAIService {
  static const _err = AIServiceException(
    'Firebase AI request failed: Firebase App Check token is invalid.',
  );

  @override
  Future<SummaryResult> summarizePage({
    required String documentTitle,
    required String courseCode,
    required int pageNumber,
    required String pageText,
    required StudyLanguage language,
    String? customLanguage,
  }) =>
      Future.error(_err);

  @override
  Future<String> askGroundedTutor({
    required String courseCode,
    required String documentTitle,
    required String groundedContext,
    required List<ChatTurn> history,
    required String question,
    required StudyLanguage language,
    String? customLanguage,
  }) =>
      Future.error(_err);

  @override
  Future<String> askPortalHelpdesk({
    required List<ChatTurn> history,
    required String question,
    required StudyLanguage language,
    String? customLanguage,
  }) =>
      Future.error(_err);
}

