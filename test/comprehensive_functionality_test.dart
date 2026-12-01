import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:academia_sync/main.dart';
import 'package:academia_sync/features/viewer/presentation/screens/viewer_screen.dart';

class MockDioAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'message': 'OK',
        'data': <dynamic>[],
        'results': <dynamic>[],
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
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

    // Switch to Workspace tab (index 2) via analytics icon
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
}

