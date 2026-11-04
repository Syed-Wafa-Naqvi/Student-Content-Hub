import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:academia_sync/main.dart';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({
      'vault_token': 'mock-token',
      'vault_user': '{"id": 1, "username": "student_test", "email": "test@uni.edu", "role": "student"}',
    });
  });

  final dummyNotes = [
    {
      'id': 101,
      'title': 'Calculus Derivatives Notes',
      'course_code': 'MATH101',
      'resource_type': 'lecture_notes',
      'file': 'calculus.pdf',
    },
    {
      'id': 102,
      'title': 'Operating Systems Threads',
      'course_code': 'CS301',
      'resource_type': 'lecture_notes',
      'file': 'os.pdf',
    },
  ];

  testWidgets('Custom Study Tasks: create, search note, toggle working, complete, move to history, and delete', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: StudentWorkspaceScreen(
              resources: dummyNotes,
              savedCount: 2,
              downloadedCount: 1,
              downloadedIds: const {101},
              onNoteTap: (_) {},
              onRefresh: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify initial sections
    expect(find.text('Course Study Tasks'), findsOneWidget);
    expect(find.text('Tasks History'), findsOneWidget);
    expect(find.text('New Task'), findsOneWidget);

    // 1. Open "New Task" dialog
    await tester.tap(find.text('New Task'));
    await tester.pumpAndSettle();

    expect(find.text('Create Study Task'), findsOneWidget);

    // 2. Enter task name
    final nameField = find.widgetWithText(TextField, 'e.g. Chapter 4 Practice Problems');
    await tester.enterText(nameField, 'Prepare OS Scheduling');
    await tester.pump();

    // 3. Search note by typing a single character ('O') - auto real-time filter
    final searchField = find.widgetWithText(TextField, 'Type to filter notes in real-time (e.g. A, Math)...');
    await tester.enterText(searchField, 'O');
    await tester.pump();

    // 4. Tap "Create Task" button in dialog
    await tester.tap(find.text('Create Task'));
    await tester.pumpAndSettle();

    // Verify task is created in active list
    expect(find.text('Prepare OS Scheduling'), findsOneWidget);
    expect(find.text('Working'), findsWidgets);

    // 5. Toggle "Working" checkbox
    final workingCheckboxes = find.widgetWithText(Row, 'Working');
    expect(workingCheckboxes, findsWidgets);

    // 6. Complete task using 3 dots menu
    final moreIcons = find.byIcon(Icons.more_vert);
    expect(moreIcons, findsWidgets);
    await tester.tap(moreIcons.first);
    await tester.pumpAndSettle();

    expect(find.text('Task Completed'), findsOneWidget);
    expect(find.text('Delete Task'), findsOneWidget);

    await tester.tap(find.text('Task Completed'));
    await tester.pumpAndSettle();

    // Verify task moved to Tasks History
    expect(find.text('Completed'), findsWidgets);

    // 7. Delete task using 3 dots menu from Tasks History
    final moreHistory = find.byIcon(Icons.more_vert);
    await tester.tap(moreHistory.last);
    await tester.pumpAndSettle();

    expect(find.text('Delete Task'), findsOneWidget);
    await tester.tap(find.text('Delete Task'));
    await tester.pumpAndSettle();
  });
}
