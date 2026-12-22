import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:academia_sync/core/app_core.dart';
import 'package:academia_sync/features/ai/ai_providers.dart';
import 'package:academia_sync/features/ai/models/ai_models.dart';
import 'package:academia_sync/features/ai/presentation/language_picker.dart';
import 'package:academia_sync/features/viewer/presentation/screens/viewer_screen.dart';

// @screen AI Hub: AIHubScreen widget
class AIHubScreen extends ConsumerStatefulWidget {
  final List<dynamic> resources;
  final Map<String, dynamic>? initialTutorResource;
  final int initialTab;
  final bool isActive;

  const AIHubScreen({
    super.key,
    required this.resources,
    this.initialTutorResource,
    this.initialTab = 0,
    this.isActive = true,
  });

  @override
  ConsumerState<AIHubScreen> createState() => _AIHubScreenState();
}

class _AIHubScreenState extends ConsumerState<AIHubScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  StudyLanguage _language = StudyLanguage.english;
  final _customLangCtrl = TextEditingController();

  // 1. Course Tutor state
  bool _courseQaMode = false;
  final _courseQaCtrl = TextEditingController();
  final Map<int, List<Map<String, dynamic>>> _messageChunks = {};
  Map<String, dynamic>? _selectedResource;
  int? _tutorSessionId;
  final List<ChatTurn> _tutorMessages = [];
  final _tutorInputCtrl = TextEditingController();
  bool _tutorLoading = false;
  String _groundedContext = '';
  String? _uploadedFileName;

  // 2. Quizzes & Weak Topics state
  final _quizTopicCtrl = TextEditingController();
  final _quizCourseCtrl = TextEditingController(text: 'CS101');
  bool _trackWeakTopics = false;
  List<QuizQuestion> _quizQuestions = [];
  int? _activeQuizId;
  final Map<String, String> _mcqAnswers = {};
  final Map<String, TextEditingController> _shortCtrls = {};
  QuizGradeResult? _quizGrade;
  bool _quizLoading = false;
  List<Map<String, dynamic>> _weakTopics = [];
  List<Map<String, dynamic>> _savedQuizzes = [];

  // 3. Study Planner state
  final _examCourseCtrl = TextEditingController();
  final _examDateCtrl = TextEditingController();
  final _examSyllabusCtrl = TextEditingController();
  int? _selectedSyllabusResourceId;
  final _deadlineCtrl = TextEditingController();
  final _timetableCtrl = TextEditingController(text: 'Mon/Wed 10:00-12:00, Tue/Thu 14:00-16:00');
  final List<Map<String, dynamic>> _examsList = [];
  final List<Map<String, dynamic>> _deadlinesList = [];
  List<Map<String, dynamic>> _studyPlans = [];
  bool _plannerLoading = false;

  // 4. Portal Helpdesk state
  int? _helpdeskSessionId;
  final List<ChatTurn> _helpdeskMessages = [];
  final _helpdeskInputCtrl = TextEditingController();
  bool _helpdeskLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this, initialIndex: widget.initialTab.clamp(0, 4));
    if (widget.initialTutorResource != null) {
      _selectedResource = widget.initialTutorResource;
    }
    _loadInitialData();
  }

  @override
  void didUpdateWidget(covariant AIHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // When leaving the AI Hub page, clear active threads so revisiting opens a fresh new chat.
    if (oldWidget.isActive && !widget.isActive) {
      _resetTutorChat();
      _resetHelpdeskChat();
    }

    final reopened = !oldWidget.isActive && widget.isActive;
    final resourceChanged = widget.initialTutorResource != null &&
        widget.initialTutorResource?['id'] != oldWidget.initialTutorResource?['id'];

    if (resourceChanged || (reopened && widget.initialTutorResource != null)) {
      _selectedResource = widget.initialTutorResource;
      _groundedContext = '';
      _resetTutorChat();
      _loadSelectedResourceContext();
      _tabController.animateTo(0);
    }

    if (widget.initialTab != oldWidget.initialTab || (reopened && widget.initialTab != _tabController.index)) {
      _tabController.animateTo(widget.initialTab.clamp(0, 3));
    }
  }

  void _resetTutorChat() {
    _tutorSessionId = null;
    _tutorMessages.clear();
    _tutorInputCtrl.clear();
    _uploadedFileName = null;
    if (_selectedResource == null) {
      _groundedContext = '';
    }
  }

  void _resetHelpdeskChat() {
    _helpdeskSessionId = null;
    _helpdeskMessages.clear();
    _helpdeskInputCtrl.clear();
  }

  String _sessionTitleFromPrompt(String prompt, {String prefix = ''}) {
    final clean = prompt.replaceAll(RegExp(r'\s+'), ' ').trim();
    final base = prefix.isNotEmpty ? '$prefix: $clean' : clean;
    if (base.length <= 60) return base;
    return '${base.substring(0, 57)}...';
  }

  List<ChatTurn> _parseSessionMessages(dynamic rawMessages) {
    return (rawMessages as List? ?? const <dynamic>[])
        .whereType<Map<dynamic, dynamic>>()
        .map((m) => ChatTurn(
              role: m['role']?.toString() ?? 'user',
              content: m['content']?.toString() ?? '',
              pageRef: (m['page_ref'] as num?)?.toInt(),
            ))
        .toList();
  }

  void _restoreSessionFromHistory(Map<String, dynamic> session, String mode) {
    final msgs = _parseSessionMessages(session['messages']);
    final sessionId = (session['id'] as num?)?.toInt();
    setState(() {
      if (mode == 'tutor') {
        _tutorSessionId = sessionId;
        _tutorMessages
          ..clear()
          ..addAll(msgs);
        _messageChunks.clear();
        final rawList = (session['messages'] as List? ?? const <dynamic>[]);
        for (int i = 0; i < rawList.length; i++) {
          final m = rawList[i];
          if (m is Map<dynamic, dynamic> && m['sources_json'] is List && (m['sources_json'] as List).isNotEmpty) {
            _messageChunks[i] = (m['sources_json'] as List)
                .whereType<Map<dynamic, dynamic>>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          }
        }
        final resId = (session['resource'] as num?)?.toInt();
        if (resId != null) {
          final match = widget.resources
              .whereType<Map<dynamic, dynamic>>()
              .map((e) => Map<String, dynamic>.from(e))
              .where((r) => (r['id'] as num?)?.toInt() == resId)
              .firstOrNull;
          if (match != null) {
            _selectedResource = match;
            _groundedContext = '';
            _loadSelectedResourceContext();
          }
        }
      } else {
        _helpdeskSessionId = sessionId;
        _helpdeskMessages
          ..clear()
          ..addAll(msgs);
      }
    });
  }

  Future<void> _openChatHistorySheet({required String mode}) async {
    final isTutor = mode == 'tutor';
    final future = ref.read(aiRepositoryProvider).fetchTutorSessions(mode: mode);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // @color AI Hub: UI color styling
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        return Container(
          height: MediaQuery.of(sheetCtx).size.height * 0.68,
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
          decoration: BoxDecoration(
            // @color AI Hub: UI color styling
            color: isDark ? VaultColors.darkBackground : VaultColors.cream,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  // @color AI Hub: UI color styling
                  const Icon(Icons.history_rounded, color: VaultColors.terracotta),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isTutor ? 'Tutor Chat History' : 'Helpdesk Chat History',
                      style: const TextStyle(fontFamily: 'serif', fontSize: 19, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    // @button AI Hub: user tap action
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: future,
                  builder: (ctx, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      // @color AI Hub: UI color styling
                      return const Center(child: CircularProgressIndicator(color: VaultColors.terracotta));
                    }
                    if (snap.hasError) {
                      return Center(
                        child: Text(
                          formatUserFacingAIError(snap.error!, contextTag: 'ChatHistory'),
                          textAlign: TextAlign.center,
                          // @color AI Hub: UI color styling
                          style: const TextStyle(color: VaultColors.mutedText),
                        ),
                      );
                    }
                    final sessions = snap.data ?? const [];
                    if (sessions.isEmpty) {
                      return const Center(
                        child: Text(
                          'No saved conversations yet. Start a new chat anytime!',
                          textAlign: TextAlign.center,
                          // @color AI Hub: UI color styling
                          style: TextStyle(color: VaultColors.mutedText),
                        ),
                      );
                    }
                    return ListView.separated(
                      itemCount: sessions.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (ctx, idx) {
                        final session = sessions[idx];
                        final rawMsgs = (session['messages'] as List? ?? const <dynamic>[])
                            .whereType<Map<dynamic, dynamic>>()
                            .toList();
                        final preview = rawMsgs.isNotEmpty
                            ? (rawMsgs.first['content']?.toString() ?? '')
                            : 'Empty conversation';
                        final course = session['course_code']?.toString() ?? '';
                        final title = session['title']?.toString() ??
                            (isTutor ? 'Course Tutor Session' : 'Portal Helpdesk');

                        return Card(
                          // @color AI Hub: UI color styling
                          color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          child: ListTile(
                            leading: CircleAvatar(
                              // @color AI Hub: UI color styling
                              backgroundColor: VaultColors.terracotta.withValues(alpha: 0.14),
                              child: Icon(
                                isTutor ? Icons.psychology_alt_outlined : Icons.support_agent_rounded,
                                // @color AI Hub: UI color styling
                                color: VaultColors.terracotta,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            subtitle: Text(
                              '${course.isNotEmpty ? '$course • ' : ''}${rawMsgs.length} msgs — $preview',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            // @button AI Hub: user tap action
                            onTap: () {
                              Navigator.of(sheetCtx).pop();
                              _restoreSessionFromHistory(session, mode);
                            },
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _customLangCtrl.dispose();
    _tutorInputCtrl.dispose();
    _courseQaCtrl.dispose();
    _quizTopicCtrl.dispose();
    _quizCourseCtrl.dispose();
    _examCourseCtrl.dispose();
    _examDateCtrl.dispose();
    _deadlineCtrl.dispose();
    _timetableCtrl.dispose();
    _helpdeskInputCtrl.dispose();
    for (final c in _shortCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    await Future.wait([
      _loadSelectedResourceContext(),
      _loadQuizzesAndWeakTopics(),
      _loadStudyPlans(),
    ]);
  }

  Future<void> _loadSelectedResourceContext() async {
    final id = (_selectedResource?['id'] as num?)?.toInt();
    if (id == null) return;
    try {
      final repo = ref.read(aiRepositoryProvider);
      final data = await repo.fetchResourceContent(id);
      final labelled = data.pages.isNotEmpty
          ? data.pages
              .map((p) => '[Resource ID: ${data.resourceId}, Title: ${data.title}, Page ${p.page}]\n${p.text}')
              .join('\n\n')
          : '[Resource ID: ${data.resourceId}, Title: ${data.title}, Page 1]\n${data.fullText}';
      if (mounted) setState(() => _groundedContext = labelled);
    } catch (_) {}
  }

  Future<void> _loadQuizzesAndWeakTopics() async {
    try {
      final repo = ref.read(aiRepositoryProvider);
      final quizzes = await repo.fetchQuizzes();
      final weak = await repo.fetchWeakTopics();
      if (mounted) {
        setState(() {
          _savedQuizzes = quizzes;
          _weakTopics = weak;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadStudyPlans() async {
    try {
      final repo = ref.read(aiRepositoryProvider);
      final plans = await repo.fetchStudyPlans();
      if (mounted) setState(() => _studyPlans = plans);
    } catch (_) {}
  }

  Future<StudyLanguage?> _resolveLanguageForPrompt(String prompt) async {
    if (detectAmbiguousUrduPrompt(prompt)) {
      final chosen = await showUrduScriptChoiceDialog(context);
      if (chosen == null) return null;
      setState(() => _language = chosen);
      return chosen;
    }
    return _language;
  }

  Future<void> _sendTutorMessage([String? preset]) async {
    final text = (preset ?? _tutorInputCtrl.text).trim();
    if (text.isEmpty || _tutorLoading) return;

    final lang = await _resolveLanguageForPrompt(text);
    if (lang == null) return;

    if (preset == null) _tutorInputCtrl.clear();
    setState(() {
      _tutorMessages.add(ChatTurn(role: 'user', content: text));
      _tutorLoading = true;
    });

    try {
      final repo = ref.read(aiRepositoryProvider);
      final ai = ref.read(vaultAiServiceProvider);

      final resId = (_selectedResource?['id'] as num?)?.toInt();
      final resTitle = _selectedResource?['title']?.toString() ?? 'General Study Material';
      final courseCode = _selectedResource?['course_code']?.toString() ?? 'GENERAL';

      if (resId != null && _groundedContext.isEmpty) {
        await _loadSelectedResourceContext();
      }

      if (_tutorSessionId == null) {
        final created = await repo.createTutorSession(
          resourceId: resId,
          courseCode: courseCode,
          mode: 'tutor',
          title: _sessionTitleFromPrompt(text, prefix: courseCode),
          language: lang.code,
        );
        _tutorSessionId = (created['id'] as num?)?.toInt();
      }

      if (_tutorSessionId != null) {
        await repo.addTutorMessage(
          sessionId: _tutorSessionId!,
          role: 'user',
          content: text,
          language: lang.code,
        );
      }

      final String reply;
      List<Map<String, dynamic>> qaChunks = const [];
      if (_courseQaMode) {
        final code = _courseQaCtrl.text.trim();
        if (code.isEmpty) {
          setState(() {
            _tutorMessages.add(const ChatTurn(role: 'assistant', content: 'Please choose a course first.'));
            _tutorLoading = false;
          });
          return;
        }
        qaChunks = await repo.retrieveCourseChunks(courseCode: code, query: text);
        if (qaChunks.isEmpty) {
          reply = 'No course material found for this question.';
        } else {
          reply = await ai.askCourseQA(
            courseCode: code,
            chunks: qaChunks,
            history: _tutorMessages.length > 1 ? _tutorMessages.sublist(0, _tutorMessages.length - 1) : const [],
            question: text,
            language: lang,
            customLanguage: _customLangCtrl.text.trim(),
          );
        }
      } else {
        reply = await ai.askGroundedTutor(
          courseCode: courseCode,
          documentTitle: _uploadedFileName ?? resTitle,
          groundedContext: _groundedContext.isNotEmpty
              ? _groundedContext
              : 'Resource: $resTitle ($courseCode)\nDescription: ${_selectedResource?['description'] ?? ''}',
          history: _tutorMessages.length > 1 ? _tutorMessages.sublist(0, _tutorMessages.length - 1) : const [],
          question: text,
          language: lang,
          customLanguage: _customLangCtrl.text.trim(),
        );
      }

      if (_tutorSessionId != null) {
        await repo.addTutorMessage(
          sessionId: _tutorSessionId!,
          role: 'assistant',
          content: reply,
          language: lang.code,
          sources: qaChunks.isNotEmpty ? qaChunks : null,
        );
      }

      if (mounted) {
        setState(() {
          _tutorMessages.add(ChatTurn(role: 'assistant', content: reply));
          if (qaChunks.isNotEmpty) {
            _messageChunks[_tutorMessages.length - 1] = qaChunks;
          }
          _tutorLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _tutorMessages.add(ChatTurn(role: 'assistant', content: formatUserFacingAIError(e, contextTag: 'CourseTutor')));
          _tutorLoading = false;
        });
      }
    }
  }

  Future<void> _openChunkInViewer(Map<String, dynamic> chunk) async {
    final resId = (chunk['resource_id'] as num?)?.toInt();
    final page = (chunk['page'] as num?)?.toInt() ?? 1;
    final title = chunk['resource_title']?.toString() ?? 'Document Viewer';
    if (resId == null) return;
    try {
      String? rawFileUrl;
      for (final r in widget.resources) {
        if (r is Map && (r['id'] as num?)?.toInt() == resId) {
          rawFileUrl = (r['file_url'] ?? r['file'])?.toString();
          break;
        }
      }
      if (rawFileUrl == null || rawFileUrl.isEmpty) {
        // @api AI Hub: backend API request
        final resp = await ref.read(dioProvider).get<dynamic>('/resources/$resId/');
        if (resp.data is Map) {
          rawFileUrl = (resp.data['file_url'] ?? resp.data['file'])?.toString();
        }
      }
      if (rawFileUrl == null || rawFileUrl.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open document file.')),
          );
        }
        return;
      }
      final resolved = resolveMediaUrl(rawFileUrl.trim());
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (ctx) => ViewerScreen(
            fileUrl: resolved,
            title: title,
            resourceId: resId,
            initialPage: page,
            dio: ref.read(dioProvider),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open document.')),
        );
      }
    }
  }

  Future<void> _sendHelpdeskMessage([String? preset]) async {
    final text = (preset ?? _helpdeskInputCtrl.text).trim();
    if (text.isEmpty || _helpdeskLoading) return;

    final lang = await _resolveLanguageForPrompt(text);
    if (lang == null) return;

    if (preset == null) _helpdeskInputCtrl.clear();
    setState(() {
      _helpdeskMessages.add(ChatTurn(role: 'user', content: text));
      _helpdeskLoading = true;
    });

    try {
      final repo = ref.read(aiRepositoryProvider);
      final ai = ref.read(vaultAiServiceProvider);

      if (_helpdeskSessionId == null) {
        final created = await repo.createTutorSession(
          mode: 'helpdesk',
          title: _sessionTitleFromPrompt(text),
          language: lang.code,
        );
        _helpdeskSessionId = (created['id'] as num?)?.toInt();
      }

      if (_helpdeskSessionId != null) {
        await repo.addTutorMessage(
          sessionId: _helpdeskSessionId!,
          role: 'user',
          content: text,
          language: lang.code,
        );
      }

      final reply = await ai.askPortalHelpdesk(
        history: _helpdeskMessages.length > 1 ? _helpdeskMessages.sublist(0, _helpdeskMessages.length - 1) : const [],
        question: text,
        language: lang,
        customLanguage: _customLangCtrl.text.trim(),
      );

      if (_helpdeskSessionId != null) {
        await repo.addTutorMessage(
          sessionId: _helpdeskSessionId!,
          role: 'assistant',
          content: reply,
          language: lang.code,
        );
      }

      if (mounted) {
        setState(() {
          _helpdeskMessages.add(ChatTurn(role: 'assistant', content: reply));
          _helpdeskLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _helpdeskMessages.add(ChatTurn(role: 'assistant', content: formatUserFacingAIError(e, contextTag: 'Helpdesk')));
          _helpdeskLoading = false;
        });
      }
    }
  }

  Future<void> _generateCustomQuiz() async {
    final topic = _quizTopicCtrl.text.trim().isNotEmpty
        ? _quizTopicCtrl.text.trim()
        : (_selectedResource?['title']?.toString() ?? 'General Review');
    final course = _quizCourseCtrl.text.trim().isNotEmpty
        ? _quizCourseCtrl.text.trim().toUpperCase()
        : (_selectedResource?['course_code']?.toString() ?? 'GEN101');

    setState(() {
      _quizLoading = true;
      _quizGrade = null;
      _mcqAnswers.clear();
    });

    try {
      final ai = ref.read(vaultAiServiceProvider);
      final repo = ref.read(aiRepositoryProvider);
      final source = _groundedContext.isNotEmpty ? _groundedContext : 'Topic: $topic\nCourse: $course';
      final qs = await ai.generatePracticeQuiz(
        topicOrTitle: topic,
        courseCode: course,
        sourceText: source,
        language: _language,
        customLanguage: _customLangCtrl.text.trim(),
      );
      final saved = await repo.saveQuiz(
        resourceId: (_selectedResource?['id'] as num?)?.toInt(),
        courseCode: course,
        title: '$course: $topic',
        language: _language.code,
        trackWeakTopics: _trackWeakTopics,
        questions: qs,
      );
      for (final c in _shortCtrls.values) {
        c.dispose();
      }
      _shortCtrls.clear();
      for (final q in qs) {
        if (q.type == 'short') _shortCtrls[q.id] = TextEditingController();
      }
      await _loadQuizzesAndWeakTopics();
      if (mounted) {
        setState(() {
          _quizQuestions = qs;
          _activeQuizId = (saved['id'] as num?)?.toInt();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatUserFacingAIError(e, contextTag: 'QuizGrade'))),
        );
      }
    } finally {
      if (mounted) setState(() => _quizLoading = false);
    }
  }

  Future<void> _submitCustomQuiz() async {
    if (_quizQuestions.isEmpty) return;
    setState(() => _quizLoading = true);
    try {
      final answers = <String, String>{};
      for (final q in _quizQuestions) {
        answers[q.id] = q.type == 'short' ? (_shortCtrls[q.id]?.text.trim() ?? '') : (_mcqAnswers[q.id] ?? '');
      }
      final ai = ref.read(vaultAiServiceProvider);
      final repo = ref.read(aiRepositoryProvider);
      final grade = await ai.gradeQuizAttempt(
        questions: _quizQuestions,
        userAnswers: answers,
        language: _language,
        customLanguage: _customLangCtrl.text.trim(),
      );
      if (_activeQuizId != null) {
        await repo.submitQuizAttempt(
          quizId: _activeQuizId!,
          answers: answers,
          gradeResult: grade,
          trackWeakTopics: _trackWeakTopics,
        );
      }
      await _loadQuizzesAndWeakTopics();
      if (mounted) setState(() => _quizGrade = grade);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatUserFacingAIError(e, contextTag: 'QuizGrade'))),
        );
      }
    } finally {
      if (mounted) setState(() => _quizLoading = false);
    }
  }

  Future<void> _generateStudyPlan() async {
    if (_examsList.isEmpty && _deadlinesList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one exam date or assignment deadline first.')),
      );
      return;
    }
    setState(() => _plannerLoading = true);
    try {
      final ai = ref.read(vaultAiServiceProvider);
      final repo = ref.read(aiRepositoryProvider);
      final timetable = _timetableCtrl.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final notes = widget.resources.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();

      final generated = await ai.buildStudyPlan(
        exams: _examsList,
        deadlines: _deadlinesList,
        timetable: timetable,
        catalogNotes: notes,
        language: _language,
        customLanguage: _customLangCtrl.text.trim(),
      );

      await repo.saveStudyPlan(
        title: generated.title,
        examDates: _examsList,
        deadlines: _deadlinesList,
        timetable: timetable,
        language: _language.code,
        aiAdvice: generated.aiAdvice,
        items: generated.items,
      );
      await _loadStudyPlans();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatUserFacingAIError(e, contextTag: 'StudyPlanner'))),
        );
      }
    } finally {
      if (mounted) setState(() => _plannerLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // @color AI Hub: UI color styling
                  const Icon(Icons.auto_awesome_rounded, color: VaultColors.terracotta, size: 26),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'AI Study Hub',
                      style: TextStyle(fontFamily: 'serif', fontSize: 25, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      // @color AI Hub: UI color styling
                      color: VaultColors.forestGreen.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Firebase AI',
                      // @color AI Hub: UI color styling
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: VaultColors.forestGreen),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              StudyLanguageSelector(
                selected: _language,
                customController: _customLangCtrl,
                onChanged: (lang) => setState(() => _language = lang),
              ),
            ],
          ),
        ),
        TabBar(
          controller: _tabController,
          isScrollable: true,
          // @color AI Hub: UI color styling
          labelColor: VaultColors.terracotta,
          // @color AI Hub: UI color styling
          indicatorColor: VaultColors.terracotta,
          tabs: const [
            Tab(icon: Icon(Icons.psychology_alt_outlined, size: 18), text: '24/7 Tutor'),
            Tab(icon: Icon(Icons.quiz_outlined, size: 18), text: 'Quizzes'),
            Tab(icon: Icon(Icons.record_voice_over_outlined, size: 18), text: 'Viva'),
            Tab(icon: Icon(Icons.event_note_outlined, size: 18), text: 'Study Planner'),
            Tab(icon: Icon(Icons.support_agent_rounded, size: 18), text: 'Helpdesk'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildTutorTab(isDark),
              _buildQuizzesTab(isDark),
              _VivaTabWidget(
                language: _language,
                customLanguage: _customLangCtrl.text.trim(),
                onOpenSource: _openChunkInViewer,
              ),
              _buildPlannerTab(isDark),
              _buildHelpdeskTab(isDark),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pickAndAnalyzeDocument() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'txt', 'md', 'csv'],
      );
      if (files.isEmpty) return;
      final file = files.first;
      final bytes = await file.readAsBytes();

      setState(() {
        _tutorLoading = true;
        _selectedResource = null;
        _uploadedFileName = file.name;
      });

      final repo = ref.read(aiRepositoryProvider);
      final extracted = await repo.extractUploadedFile(
        bytes: bytes,
        filename: file.name,
      );
      final text = (extracted['full_text']?.toString() ?? '').trim();
      setState(() {
        _groundedContext = text;
      });

      final pendingQuestion = _tutorInputCtrl.text.trim();
      if (pendingQuestion.isNotEmpty) {
        await _sendTutorMessage();
        return;
      }

      if (text.isEmpty) {
        setState(() {
          _tutorMessages.add(ChatTurn(
            role: 'assistant',
            content: 'I uploaded **${file.name}**, but could not extract readable text from it. Please try another document or ask me a question directly.',
          ));
          _tutorLoading = false;
        });
        return;
      }

      final ai = ref.read(vaultAiServiceProvider);
      final reply = await ai.analyzeUploadedDocument(
        filename: file.name,
        extractedText: text,
        language: _language,
        customLanguage: _customLangCtrl.text,
      );
      if (mounted) {
        setState(() {
          _tutorMessages.add(ChatTurn(role: 'user', content: 'Uploaded: ${file.name}'));
          _tutorMessages.add(ChatTurn(role: 'assistant', content: reply));
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _tutorMessages.add(ChatTurn(role: 'assistant', content: 'Could not process the uploaded file: $e'));
        });
      }
    } finally {
      if (mounted) setState(() => _tutorLoading = false);
    }
  }

  Widget _buildTutorTab(bool isDark) {
    final resourceItems = widget.resources.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
    final selectedId = (_selectedResource?['id'] as num?)?.toInt();
    final currentMatch = resourceItems.where((r) => (r['id'] as num?)?.toInt() == selectedId).firstOrNull;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Note / General Tutor', style: TextStyle(fontSize: 12)),
                selected: !_courseQaMode,
                onSelected: (_) => setState(() => _courseQaMode = false),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Ask This Course', style: TextStyle(fontSize: 12)),
                selected: _courseQaMode,
                onSelected: (_) => setState(() => _courseQaMode = true),
              ),
            ],
          ),
        ),
        if (_courseQaMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Autocomplete<Map<String, dynamic>>(
              displayStringForOption: (opt) => '${opt['name']} (${opt['code']})',
              optionsBuilder: (textEditingValue) async {
                final q = textEditingValue.text.trim();
                _courseQaCtrl.text = q;
                if (q.isEmpty) return const Iterable<Map<String, dynamic>>.empty();
                try {
                  // @api AI Hub: backend API request
                  final resp = await ref.read(dioProvider).get<dynamic>('/courses/', queryParameters: {'search': q});
                  final list = (resp.data is Map && resp.data['results'] is List)
                      ? resp.data['results'] as List<dynamic>
                      : (resp.data is List ? resp.data as List<dynamic> : const <dynamic>[]);
                  return list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e));
                } catch (_) {
                  return const Iterable<Map<String, dynamic>>.empty();
                }
              },
              onSelected: (opt) {
                _courseQaCtrl.text = opt['code']?.toString() ?? '';
              },
              fieldViewBuilder: (ctx, ctrl, focusNode, onSubmitted) {
                return TextField(
                  controller: ctrl,
                  focusNode: focusNode,
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: 'Course (e.g. Data Structures (CS101))',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                );
              },
            ),
          ),
        if (!_courseQaMode)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  isExpanded: true,
                  initialValue: currentMatch != null ? selectedId : null,
                  hint: const Text(
                    'Select a Syllabus / Note (Optional)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13),
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: 'Ground Tutor in Syllabus / Note',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: [
                    if (_selectedResource != null)
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text(
                          'Clear selection',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ...resourceItems.map((r) {
                      final id = (r['id'] as num).toInt();
                      return DropdownMenuItem<int?>(
                        value: id,
                        child: Text(
                          '${r['course_code'] ?? ''} • ${r['title'] ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      );
                    }),
                  ],
                  onChanged: (val) {
                    if (val == null) {
                      setState(() {
                        _selectedResource = null;
                        _uploadedFileName = null;
                        _groundedContext = '';
                        _tutorSessionId = null;
                        _tutorMessages.clear();
                      });
                      return;
                    }
                    final found = resourceItems.firstWhere((r) => (r['id'] as num).toInt() == val);
                    setState(() {
                      _selectedResource = found;
                      _uploadedFileName = null;
                      _groundedContext = '';
                      _tutorSessionId = null;
                      _tutorMessages.clear();
                    });
                    _loadSelectedResourceContext();
                  },
                ),
              ),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  // @color AI Hub: UI color styling
                  side: BorderSide(color: VaultColors.terracotta.withValues(alpha: 0.45)),
                  // @color AI Hub: UI color styling
                  foregroundColor: VaultColors.terracotta,
                ),
                // @button AI Hub: user tap action
                onPressed: () => _openChatHistorySheet(mode: 'tutor'),
                icon: const Icon(Icons.history_rounded, size: 17),
                label: const Text('History', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
              IconButton(
                tooltip: 'New Chat',
                // @color AI Hub: UI color styling
                icon: const Icon(Icons.add_comment_outlined, color: VaultColors.terracotta),
                // @button AI Hub: user tap action
                onPressed: () => setState(_resetTutorChat),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              ActionChip(
                label: const Text('Guide me step-by-step', style: TextStyle(fontSize: 12)),
                // @button AI Hub: user tap action
                onPressed: () => _sendTutorMessage('Guide me step-by-step through the main concept in this document.'),
              ),
              const SizedBox(width: 6),
              ActionChip(
                label: const Text('Explain in Urdu', style: TextStyle(fontSize: 12)),
                // @button AI Hub: user tap action
                onPressed: () => _sendTutorMessage('Kindly explain the key concept of this note in Urdu.'),
              ),
              const SizedBox(width: 6),
              ActionChip(
                label: const Text('Check my understanding', style: TextStyle(fontSize: 12)),
                // @button AI Hub: user tap action
                onPressed: () => _sendTutorMessage('Ask me one practice question from this reading and wait for my attempt.'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _tutorMessages.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Ask any concept question! Your 24/7 Course Tutor stays grounded in the selected lecture note and guides you step by step.',
                      textAlign: TextAlign.center,
                      // @color AI Hub: UI color styling
                      style: TextStyle(color: VaultColors.mutedText),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: _tutorMessages.length,
                  itemBuilder: (ctx, i) {
                    final chunks = _messageChunks[i];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildChatBubble(_tutorMessages[i], isDark),
                        if (chunks != null && chunks.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: chunks.map((c) {
                                return ActionChip(
                                  label: Text('${c['resource_title']} – page ${c['page']}', style: const TextStyle(fontSize: 11)),
                                  // @button AI Hub: user tap action
                                  onPressed: () => _openChunkInViewer(c),
                                );
                              }).toList(),
                            ),
                          ),
                      ],
                    );
                  },
                ),
        ),
        // @color AI Hub: UI color styling
        if (_tutorLoading) const LinearProgressIndicator(color: VaultColors.terracotta),
        if (_uploadedFileName != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Row(
              children: [
                Chip(
                  // @color AI Hub: UI color styling
                  avatar: const Icon(Icons.description_outlined, size: 16, color: VaultColors.terracotta),
                  label: Text(_uploadedFileName!, style: const TextStyle(fontSize: 12)),
                  onDeleted: () => setState(() {
                    _uploadedFileName = null;
                    _groundedContext = '';
                  }),
                ),
              ],
            ),
          ),
        Row(
          children: [
            IconButton(
              tooltip: _selectedResource != null
                  ? 'Clear selected note to upload a custom file'
                  : 'Upload PDF, Word, PPT, Excel, or text file',
              icon: Icon(
                Icons.attach_file_rounded,
                // @color AI Hub: UI color styling
                color: _selectedResource != null ? VaultColors.mutedText : VaultColors.terracotta,
              ),
              // @button AI Hub: user tap action
              onPressed: (_tutorLoading || _selectedResource != null) ? null : _pickAndAnalyzeDocument,
            ),
            Expanded(
              child: _buildChatInput(
                controller: _tutorInputCtrl,
                hint: 'Ask your tutor or upload a document...',
                onSend: () => _sendTutorMessage(),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuizzesTab(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _quizCourseCtrl,
            decoration: InputDecoration(
              isDense: true,
              labelText: 'Course Code',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _quizTopicCtrl,
            decoration: InputDecoration(
              isDense: true,
              labelText: 'Topic / Exam Focus (or uses selected note)',
              hintText: 'e.g. Binary Search Trees, Normalization, Neural Nets',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Track my weak topics', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            subtitle: const Text('Only recorded if you opt in.', style: TextStyle(fontSize: 12)),
            value: _trackWeakTopics,
            // @color AI Hub: UI color styling
            activeTrackColor: VaultColors.forestGreen.withValues(alpha: 0.5),
            // @color AI Hub: UI color styling
            activeThumbColor: VaultColors.forestGreen,
            onChanged: (v) => setState(() => _trackWeakTopics = v),
          ),
          ElevatedButton.icon(
            // @color AI Hub: UI color styling
            style: ElevatedButton.styleFrom(backgroundColor: VaultColors.terracotta, foregroundColor: Colors.white),
            // @button AI Hub: user tap action
            onPressed: _quizLoading ? null : _generateCustomQuiz,
            icon: const Icon(Icons.auto_awesome, size: 18),
            label: const Text('Generate Custom Practice Test'),
          ),
          if (_quizLoading)
            // @color AI Hub: UI color styling
            const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(color: VaultColors.terracotta))),
          if (_quizQuestions.isNotEmpty) ...[
            const SizedBox(height: 14),
            ..._quizQuestions.map((q) {
              final fb = _quizGrade?.perQuestion.where((p) => p.questionId == q.id).firstOrNull;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  // @color AI Hub: UI color styling
                  color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    // @color AI Hub: UI color styling
                    color: fb == null ? (isDark ? VaultColors.darkBorder : Colors.black12) : (fb.isCorrect ? VaultColors.forestGreen : Colors.red),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${q.id}. ${q.question}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    if (q.sourceResourceId != null && q.sourcePage != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: ActionChip(
                          label: Text(
                            'From: ${q.sourceResourceTitle ?? 'Document'} – page ${q.sourcePage}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          // @button AI Hub: user tap action
                          onPressed: () => _openChunkInViewer({
                            'resource_id': q.sourceResourceId,
                            'resource_title': q.sourceResourceTitle ?? 'Document',
                            'page': q.sourcePage,
                          }),
                        ),
                      ),
                    const SizedBox(height: 8),
                    if (q.type == 'mcq' && q.options.isNotEmpty)
                      ...q.options.map((opt) {
                        final sel = _mcqAnswers[q.id] == opt;
                        return InkWell(
                          // @button AI Hub: user tap action
                          onTap: () => setState(() => _mcqAnswers[q.id] = opt),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              // @color AI Hub: UI color styling
                              color: sel ? VaultColors.terracotta.withValues(alpha: 0.15) : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              // @color AI Hub: UI color styling
                              border: Border.all(color: sel ? VaultColors.terracotta : Colors.grey.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              children: [
                                // @color AI Hub: UI color styling
                                Icon(sel ? Icons.radio_button_checked : Icons.radio_button_off, size: 16, color: VaultColors.terracotta),
                                const SizedBox(width: 8),
                                Expanded(child: Text(opt, style: const TextStyle(fontSize: 13))),
                              ],
                            ),
                          ),
                        );
                      })
                    else
                      TextField(
                        controller: _shortCtrls[q.id],
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: 'Write your answer/solution for AI feedback...',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    if (fb != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${fb.isCorrect ? "Correct" : "Needs Work"}: ${fb.feedback}',
                        // @color AI Hub: UI color styling
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: fb.isCorrect ? VaultColors.forestGreen : Colors.red.shade700),
                      ),
                    ],
                  ],
                ),
              );
            }),
            ElevatedButton(
              // @color AI Hub: UI color styling
              style: ElevatedButton.styleFrom(backgroundColor: VaultColors.forestGreen, foregroundColor: Colors.white),
              // @button AI Hub: user tap action
              onPressed: _quizLoading ? null : _submitCustomQuiz,
              child: const Text('Submit Solution & Get Feedback'),
            ),
            if (_quizGrade != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  // @color AI Hub: UI color styling
                  color: VaultColors.forestGreen.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Score: ${_quizGrade!.score} / ${_quizGrade!.totalQuestions}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 4),
                    StudyLocalizedText(_quizGrade!.overallFeedback, language: _language),
                  ],
                ),
              ),
            ],
          ],
          if (_weakTopics.isNotEmpty) ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Opt-in Weak Topics', style: TextStyle(fontFamily: 'serif', fontSize: 17, fontWeight: FontWeight.bold)),
                TextButton(
                  // @button AI Hub: user tap action
                  onPressed: () async {
                    await ref.read(aiRepositoryProvider).clearWeakTopics();
                    _loadQuizzesAndWeakTopics();
                  },
                  // @color AI Hub: UI color styling
                  child: const Text('Clear All', style: TextStyle(color: Colors.red, fontSize: 12)),
                ),
              ],
            ),
            ..._weakTopics.map((wt) {
              final resolved = wt['is_resolved'] == true;
              return Card(
                // @color AI Hub: UI color styling
                color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                child: ListTile(
                  // @color AI Hub: UI color styling
                  leading: Icon(resolved ? Icons.check_circle : Icons.track_changes, color: resolved ? VaultColors.forestGreen : VaultColors.terracotta),
                  title: Text('${wt['course_code']} • ${wt['topic']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  subtitle: Text('Missed ${wt['miss_count']}x — ${wt['last_feedback'] ?? ''}', style: const TextStyle(fontSize: 12)),
                  trailing: IconButton(
                    icon: Icon(resolved ? Icons.undo : Icons.check, size: 18),
                    // @button AI Hub: user tap action
                    onPressed: () async {
                      await ref.read(aiRepositoryProvider).toggleWeakTopicResolved((wt['id'] as num).toInt());
                      _loadQuizzesAndWeakTopics();
                    },
                  ),
                ),
              );
            }),
          ],
          if (_savedQuizzes.isNotEmpty) ...[
            const SizedBox(height: 16),
            // @color AI Hub: UI color styling
            Text('Saved Practice Quizzes (${_savedQuizzes.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: VaultColors.mutedText)),
          ],
        ],
      ),
    );
  }

  Future<void> _replanStudyPlan() async {
    setState(() => _plannerLoading = true);
    try {
      final repo = ref.read(aiRepositoryProvider);
      final ai = ref.read(vaultAiServiceProvider);
      final vivas = await repo.fetchVivaSessions();
      final completed = <String>[];
      for (final p in _studyPlans) {
        final items = (p['items'] as List? ?? const <dynamic>[]);
        for (final it in items) {
          if (it is Map && it['is_completed'] == true) {
            completed.add(it['topic']?.toString() ?? '');
          }
        }
      }
      final enrichedExams = <Map<String, dynamic>>[];
      for (final ex in _examsList) {
        final copy = Map<String, dynamic>.from(ex);
        final sylId = (copy['syllabus_resource_id'] as num?)?.toInt();
        if (sylId != null && (copy['syllabus_topics']?.toString().isEmpty ?? true)) {
          try {
            final c = await repo.fetchResourceContent(sylId);
            copy['syllabus_topics'] = c.fullText.length > 1500 ? c.fullText.substring(0, 1500) : c.fullText;
          } catch (_) {}
        }
        enrichedExams.add(copy);
      }
      final scoreSummary = [
        ..._savedQuizzes.take(5).map((q) => 'Quiz ${q['course_code']}: ${q['score'] ?? ''}'),
        ...vivas.take(5).map((v) => 'Viva ${v['course_code']}: ${v['score_out_of_10']}/10'),
      ];
      final slots = _timetableCtrl.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      final generated = await ai.buildStudyPlan(
        exams: enrichedExams,
        deadlines: [
          ..._deadlinesList,
          if (_weakTopics.isNotEmpty)
            {'title': 'Weak topics (prioritize): ${_weakTopics.map((w) => w['topic']).join(', ')}', 'date': ''},
          if (scoreSummary.isNotEmpty) {'title': 'Recent scores: ${scoreSummary.join(', ')}', 'date': ''},
          if (completed.isNotEmpty) {'title': 'Keep completed: ${completed.join(', ')}', 'date': ''},
        ],
        timetable: slots,
        catalogNotes: widget.resources.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList(),
        language: _language,
        customLanguage: _customLangCtrl.text.trim(),
      );
      await repo.saveStudyPlan(
        title: generated.title,
        aiAdvice: generated.aiAdvice,
        examDates: enrichedExams,
        deadlines: _deadlinesList,
        timetable: slots,
        items: generated.items,
        language: _language.code,
      );
      await _loadStudyPlans();
    } catch (_) {}
    if (mounted) setState(() => _plannerLoading = false);
  }

  Widget _buildPlannerTab(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              // @color AI Hub: UI color styling
              color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
              borderRadius: BorderRadius.circular(16),
              // @color AI Hub: UI color styling
              border: Border.all(color: isDark ? VaultColors.darkBorder : Colors.black12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Build AI Revision Schedule', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _examCourseCtrl,
                        decoration: InputDecoration(isDense: true, labelText: 'Exam Course', hintText: 'CS201', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _examDateCtrl,
                        decoration: InputDecoration(isDense: true, labelText: 'Exam Date', hintText: '2026-12-18', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                      ),
                    ),
                    IconButton(
                      // @color AI Hub: UI color styling
                      icon: const Icon(Icons.add_circle, color: VaultColors.terracotta),
                      // @button AI Hub: user tap action
                      onPressed: () {
                        if (_examCourseCtrl.text.trim().isEmpty || _examDateCtrl.text.trim().isEmpty) return;
                        setState(() {
                          _examsList.add({
                            'course': _examCourseCtrl.text.trim().toUpperCase(),
                            'date': _examDateCtrl.text.trim(),
                            if (_examSyllabusCtrl.text.trim().isNotEmpty) 'syllabus_topics': _examSyllabusCtrl.text.trim(),
                            if (_selectedSyllabusResourceId != null) 'syllabus_resource_id': _selectedSyllabusResourceId,
                          });
                          _examCourseCtrl.clear();
                          _examDateCtrl.clear();
                          _examSyllabusCtrl.clear();
                          _selectedSyllabusResourceId = null;
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _examSyllabusCtrl,
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: 'Syllabus Topics (comma separated, optional)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                if (_examsList.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    children: _examsList
                        .asMap()
                        .entries
                        .map((e) {
                          final dt = DateTime.tryParse(e.value['date']?.toString() ?? '');
                          final daysLeft = dt?.difference(DateTime.now()).inDays;
                          final countdown = daysLeft == null
                              ? ''
                              : (daysLeft < 0 ? ' • Past' : (daysLeft == 0 ? ' • Today' : ' • $daysLeft days left'));
                          return Chip(
                            label: Text('${e.value['course']} (${e.value['date']})$countdown', style: const TextStyle(fontSize: 11)),
                            onDeleted: () => setState(() => _examsList.removeAt(e.key)),
                          );
                        })
                        .toList(),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _deadlineCtrl,
                        decoration: InputDecoration(isDense: true, labelText: 'Assignment Deadline', hintText: 'AI301 Report - Dec 14', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                      ),
                    ),
                    IconButton(
                      // @color AI Hub: UI color styling
                      icon: const Icon(Icons.add_circle, color: VaultColors.forestGreen),
                      // @button AI Hub: user tap action
                      onPressed: () {
                        if (_deadlineCtrl.text.trim().isEmpty) return;
                        setState(() {
                          _deadlinesList.add({'title': _deadlineCtrl.text.trim()});
                          _deadlineCtrl.clear();
                        });
                      },
                    ),
                  ],
                ),
                if (_deadlinesList.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    children: _deadlinesList
                        .asMap()
                        .entries
                        .map((e) => Chip(
                              label: Text('${e.value['title']}', style: const TextStyle(fontSize: 11)),
                              onDeleted: () => setState(() => _deadlinesList.removeAt(e.key)),
                            ))
                        .toList(),
                  ),
                const SizedBox(height: 8),
                TextField(
                  controller: _timetableCtrl,
                  decoration: InputDecoration(isDense: true, labelText: 'Class Timetable Slots (comma separated)', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        // @color AI Hub: UI color styling
                        style: ElevatedButton.styleFrom(backgroundColor: VaultColors.terracotta, foregroundColor: Colors.white),
                        // @button AI Hub: user tap action
                        onPressed: _plannerLoading ? null : _generateStudyPlan,
                        icon: const Icon(Icons.calendar_month_rounded, size: 18),
                        label: const Text('Generate & Save Revision Plan'),
                      ),
                    ),
                    if (_studyPlans.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        // @button AI Hub: user tap action
                        onPressed: _plannerLoading ? null : _replanStudyPlan,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Re-plan'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (_plannerLoading)
            // @color AI Hub: UI color styling
            const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(color: VaultColors.terracotta))),
          const SizedBox(height: 14),
          ..._studyPlans.map((plan) {
            final planId = (plan['id'] as num).toInt();
            final items = (plan['items'] as List? ?? []).whereType<Map<dynamic, dynamic>>().toList();
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                // @color AI Hub: UI color styling
                color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                borderRadius: BorderRadius.circular(16),
                // @color AI Hub: UI color styling
                border: Border.all(color: isDark ? VaultColors.darkBorder : Colors.black12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(plan['title']?.toString() ?? 'Study Plan', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                      IconButton(
                        // @color AI Hub: UI color styling
                        icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                        // @button AI Hub: user tap action
                        onPressed: () async {
                          await ref.read(aiRepositoryProvider).deleteStudyPlan(planId);
                          _loadStudyPlans();
                        },
                      ),
                    ],
                  ),
                  if ((plan['ai_advice']?.toString() ?? '').isNotEmpty) ...[
                    // @color AI Hub: UI color styling
                    Text(plan['ai_advice'].toString(), style: const TextStyle(fontSize: 12.5, color: VaultColors.mutedText)),
                    const SizedBox(height: 8),
                  ],
                  ...items.map((item) {
                    final itemId = (item['id'] as num).toInt();
                    final done = item['is_completed'] == true;
                    return CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: done,
                      // @color AI Hub: UI color styling
                      activeColor: VaultColors.forestGreen,
                      title: Text(
                        '${item['course_code'] ?? ''} • ${item['topic'] ?? ''}',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, decoration: done ? TextDecoration.lineThrough : null),
                      ),
                      subtitle: Text('${item['scheduled_date'] ?? ''} (${item['time_slot'] ?? ''})', style: const TextStyle(fontSize: 11.5)),
                      onChanged: (v) async {
                        await ref.read(aiRepositoryProvider).toggleStudyPlanItem(itemId, v ?? false);
                        _loadStudyPlans();
                      },
                    );
                  }),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildHelpdeskTab(bool isDark) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Row(
            children: [
              // @color AI Hub: UI color styling
              const Icon(Icons.support_agent_rounded, color: VaultColors.terracotta, size: 20),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Portal Helpdesk',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  // @color AI Hub: UI color styling
                  side: BorderSide(color: VaultColors.terracotta.withValues(alpha: 0.45)),
                  // @color AI Hub: UI color styling
                  foregroundColor: VaultColors.terracotta,
                ),
                // @button AI Hub: user tap action
                onPressed: () => _openChatHistorySheet(mode: 'helpdesk'),
                icon: const Icon(Icons.history_rounded, size: 17),
                label: const Text('History', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
              IconButton(
                tooltip: 'New Helpdesk Chat',
                // @color AI Hub: UI color styling
                icon: const Icon(Icons.add_comment_outlined, color: VaultColors.terracotta),
                // @button AI Hub: user tap action
                onPressed: () => setState(_resetHelpdeskChat),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ActionChip(
                  label: const Text('How do I upload a note?', style: TextStyle(fontSize: 12)),
                  // @button AI Hub: user tap action
                  onPressed: () => _sendHelpdeskMessage('How do I upload a note and what file formats are allowed?'),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  label: const Text('Why duplicate 409 error?', style: TextStyle(fontSize: 12)),
                  // @button AI Hub: user tap action
                  onPressed: () => _sendHelpdeskMessage('What does duplicate file detection mean when uploading?'),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  label: const Text('Help in Urdu', style: TextStyle(fontSize: 12)),
                  // @button AI Hub: user tap action
                  onPressed: () => _sendHelpdeskMessage('Portal ki main features Urdu mein samjha dein.'),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _helpdeskMessages.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Ask anything about Student Vault features — OTP signup, uploads, 20MB limits, reporting, bookmarks, or admin approvals.',
                      textAlign: TextAlign.center,
                      // @color AI Hub: UI color styling
                      style: TextStyle(color: VaultColors.mutedText),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: _helpdeskMessages.length,
                  itemBuilder: (ctx, i) => _buildChatBubble(_helpdeskMessages[i], isDark),
                ),
        ),
        // @color AI Hub: UI color styling
        if (_helpdeskLoading) const LinearProgressIndicator(color: VaultColors.forestGreen),
        _buildChatInput(
          controller: _helpdeskInputCtrl,
          hint: 'Ask Portal Helpdesk...',
          onSend: () => _sendHelpdeskMessage(),
        ),
      ],
    );
  }

  Widget _buildChatBubble(ChatTurn turn, bool isDark) {
    final isUser = turn.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 520),
        decoration: BoxDecoration(
          color: isUser
              // @color AI Hub: UI color styling
              ? VaultColors.terracotta
              // @color AI Hub: UI color styling
              : (isDark ? VaultColors.darkCard : VaultColors.creamCard),
          borderRadius: BorderRadius.circular(16),
          // @color AI Hub: UI color styling
          border: isUser ? null : Border.all(color: isDark ? VaultColors.darkBorder : Colors.black12),
        ),
        child: StudyLocalizedText(
          turn.content,
          language: isUser ? StudyLanguage.english : _language,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            // @color AI Hub: UI color styling
            color: isUser ? Colors.white : (isDark ? Colors.white : VaultColors.charcoal),
          ),
        ),
      ),
    );
  }

  Widget _buildChatInput({
    required TextEditingController controller,
    required String hint,
    required VoidCallback onSend,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              onSubmitted: (_) => onSend(),
              decoration: InputDecoration(
                isDense: true,
                hintText: hint,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              ),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            // @color AI Hub: UI color styling
            backgroundColor: VaultColors.terracotta,
            child: IconButton(
              // @color AI Hub: UI color styling
              icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
              // @button AI Hub: user tap action
              onPressed: onSend,
            ),
          ),
        ],
      ),
    );
  }
}

// @screen Viva: VivaTabWidget widget
class _VivaTabWidget extends ConsumerStatefulWidget {
  final StudyLanguage language;
  final String customLanguage;
  final Future<void> Function(Map<String, dynamic> chunk) onOpenSource;

  const _VivaTabWidget({
    required this.language,
    required this.customLanguage,
    required this.onOpenSource,
  });

  @override
  ConsumerState<_VivaTabWidget> createState() => _VivaTabWidgetState();
}

class _VivaTabWidgetState extends ConsumerState<_VivaTabWidget> {
  final _courseCtrl = TextEditingController();
  final _answerCtrl = TextEditingController();
  int _numQuestions = 5;
  bool _trackWeakTopics = false;
  bool _loading = false;
  bool _inProgress = false;
  bool _completed = false;
  String? _error;

  List<Map<String, dynamic>> _chunks = [];
  List<Map<String, dynamic>> _questions = [];
  List<Map<String, dynamic>> _turns = [];
  int _currentIdx = 0;
  String? _followUpQuestion;
  double _scoreOutOf10 = 0.0;
  List<Map<String, dynamic>> _pastVivas = [];

  @override
  void initState() {
    super.initState();
    _loadPastVivas();
  }

  @override
  void dispose() {
    _courseCtrl.dispose();
    _answerCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPastVivas() async {
    try {
      final list = await ref.read(aiRepositoryProvider).fetchVivaSessions();
      if (mounted) setState(() => _pastVivas = list);
    } catch (_) {}
  }

  Future<void> _startViva() async {
    final code = _courseCtrl.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Please choose a course first.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _completed = false;
      _turns.clear();
      _currentIdx = 0;
      _followUpQuestion = null;
    });
    try {
      final repo = ref.read(aiRepositoryProvider);
      final chunks = await repo.retrieveCourseChunks(courseCode: code, query: '');
      if (chunks.isEmpty) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'No course material found for $code.';
          });
        }
        return;
      }
      _chunks = chunks;
      final sourceText = chunks
          .map((c) => '[Resource ID: ${c['resource_id']}, Title: ${c['resource_title']}, Page ${c['page']}]\n${c['text']}')
          .join('\n\n');
      final generated = await ref.read(vaultAiServiceProvider).generatePracticeQuiz(
            courseCode: code,
            topicOrTitle: 'Oral Viva Examination',
            sourceText: sourceText,
            questionCount: _numQuestions,
            language: widget.language,
            customLanguage: widget.customLanguage,
          );
      _questions = generated
          .take(_numQuestions)
          .map((q) => {
                'question': q.question,
                'topic': q.topic,
                'source_resource_id': q.sourceResourceId ?? chunks.first['resource_id'],
                'source_resource_title': q.sourceResourceTitle ?? chunks.first['resource_title'],
                'source_page': q.sourcePage ?? chunks.first['page'],
              })
          .toList();
      if (mounted) {
        setState(() {
          _loading = false;
          _inProgress = _questions.isNotEmpty;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = formatUserFacingAIError(e, contextTag: 'VivaSimulator');
        });
      }
    }
  }

  Future<void> _submitAnswer() async {
    final ans = _answerCtrl.text.trim();
    if (ans.isEmpty || _currentIdx >= _questions.length) return;
    final q = _questions[_currentIdx];
    final askedQ = _followUpQuestion ?? q['question'].toString();
    final isFollowUp = _followUpQuestion != null;
    final sourceCtx = _chunks.isNotEmpty ? _chunks.first['text']?.toString() ?? '' : '';

    setState(() => _loading = true);
    try {
      final eval = await ref.read(vaultAiServiceProvider).evaluateVivaAnswer(
            courseCode: _courseCtrl.text.trim(),
            question: askedQ,
            answer: ans,
            sourceContext: sourceCtx,
            allowFollowUp: !isFollowUp,
            language: widget.language,
            customLanguage: widget.customLanguage,
          );
      _answerCtrl.clear();
      final rating = eval['rating']?.toString() ?? 'partial';
      final followUp = eval['follow_up']?.toString() ?? '';

      _turns.add({
        'question': askedQ,
        'answer': ans,
        'rating': rating,
        'what_was_good': eval['what_was_good']?.toString() ?? '',
        'what_was_missing': eval['what_was_missing']?.toString() ?? '',
        'correct_idea': eval['correct_idea']?.toString() ?? '',
        'source_resource_id': q['source_resource_id'],
        'source_resource_title': q['source_resource_title'],
        'source_page': q['source_page'],
        'topic': q['topic'],
      });

      if (!isFollowUp && (rating == 'weak' || rating == 'partial') && followUp.isNotEmpty) {
        if (mounted) {
          setState(() {
            _followUpQuestion = followUp;
            _loading = false;
          });
        }
        return;
      }

      _followUpQuestion = null;
      if (_currentIdx + 1 < _questions.length) {
        if (mounted) {
          setState(() {
            _currentIdx++;
            _loading = false;
          });
        }
      } else {
        await _finishViva();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = formatUserFacingAIError(e, contextTag: 'VivaSimulator');
        });
      }
    }
  }

  Future<void> _finishViva() async {
    double total = 0;
    for (final t in _turns) {
      final r = t['rating']?.toString() ?? 'partial';
      if (r == 'strong') {
        total += 1.0;
      } else if (r == 'partial') {
        total += 0.5;
      }
    }
    final score = _turns.isEmpty ? 0.0 : double.parse(((total / _turns.length) * 10.0).toStringAsFixed(1));
    try {
      await ref.read(aiRepositoryProvider).saveVivaSession(
            courseCode: _courseCtrl.text.trim(),
            numQuestions: _questions.length,
            scoreOutOf10: score,
            questions: _questions,
            turns: _turns,
            summary: {'score_out_of_10': score},
          );
      if (_trackWeakTopics) {
        final weak = _turns
            .where((t) => t['rating'] == 'weak')
            .map((t) => t['topic']?.toString() ?? '')
            .where((t) => t.isNotEmpty)
            .toSet()
            .toList();
        if (weak.isNotEmpty) {
          // @api Viva: backend API request
          await ref.read(dioProvider).post<dynamic>('ai/weak-topics/', data: {
            'course_code': _courseCtrl.text.trim(),
            'topics': weak,
          });
        }
      }
      await _loadPastVivas();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _scoreOutOf10 = score;
        _inProgress = false;
        _completed = true;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Viva Simulator', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        if (!_inProgress) ...[
          Autocomplete<Map<String, dynamic>>(
            displayStringForOption: (opt) => '${opt['name']} (${opt['code']})',
            optionsBuilder: (val) async {
              final q = val.text.trim();
              _courseCtrl.text = q;
              if (q.isEmpty) return const Iterable<Map<String, dynamic>>.empty();
              try {
                // @api Viva: backend API request
                final resp = await ref.read(dioProvider).get<dynamic>('/courses/', queryParameters: {'search': q});
                final list = (resp.data is Map && resp.data['results'] is List)
                    ? resp.data['results'] as List<dynamic>
                    : (resp.data is List ? resp.data as List<dynamic> : const <dynamic>[]);
                return list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e));
              } catch (_) {
                return const Iterable<Map<String, dynamic>>.empty();
              }
            },
            onSelected: (opt) => _courseCtrl.text = opt['code']?.toString() ?? '',
            fieldViewBuilder: (ctx, ctrl, focus, onSub) => TextField(
              controller: ctrl,
              focusNode: focus,
              decoration: InputDecoration(
                isDense: true,
                labelText: 'Course (e.g. CS101)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text('Questions: '),
              DropdownButton<int>(
                value: _numQuestions,
                items: const [3, 5, 8, 10]
                    .map((n) => DropdownMenuItem<int>(value: n, child: Text('$n')))
                    .toList(),
                onChanged: (v) => setState(() => _numQuestions = v ?? 5),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Track weak topics', style: TextStyle(fontSize: 12)),
                  value: _trackWeakTopics,
                  onChanged: (v) => setState(() => _trackWeakTopics = v ?? false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            // @button Viva: user tap action
            onPressed: _loading ? null : _startViva,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Start Viva'),
          ),
        ],
        if (_loading) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: LinearProgressIndicator()),
        if (_error != null) ...[
          const SizedBox(height: 8),
          // @color Viva: UI color styling
          Text(_error!, style: const TextStyle(color: Colors.red)),
        ],
        if (_inProgress && _currentIdx < _questions.length) ...[
          const SizedBox(height: 12),
          Text('Question ${_currentIdx + 1} of ${_questions.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(_followUpQuestion ?? _questions[_currentIdx]['question'].toString(), style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 10),
          TextField(
            controller: _answerCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Your answer',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            // @button Viva: user tap action
            onPressed: _loading ? null : _submitAnswer,
            child: const Text('Submit Answer'),
          ),
        ],
        if (_completed) ...[
          const SizedBox(height: 16),
          Text('Score: $_scoreOutOf10 / 10', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ..._turns.map((t) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${t['question']} (${t['rating']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      if ((t['what_was_good']?.toString() ?? '').isNotEmpty) Text('Good: ${t['what_was_good']}'),
                      if ((t['what_was_missing']?.toString() ?? '').isNotEmpty) Text('Missing: ${t['what_was_missing']}'),
                      if ((t['correct_idea']?.toString() ?? '').isNotEmpty) Text('Idea: ${t['correct_idea']}'),
                      if (t['source_resource_id'] != null && t['source_page'] != null)
                        ActionChip(
                          label: Text('From: ${t['source_resource_title'] ?? 'Document'} – page ${t['source_page']}',
                              style: const TextStyle(fontSize: 11)),
                          // @button Viva: user tap action
                          onPressed: () => widget.onOpenSource({
                            'resource_id': t['source_resource_id'],
                            'resource_title': t['source_resource_title'] ?? 'Document',
                            'page': t['source_page'],
                          }),
                        ),
                    ],
                  ),
                ),
              )),
        ],
        if (_pastVivas.isNotEmpty) ...[
          const SizedBox(height: 20),
          const Text('Past Vivas', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ..._pastVivas.map((v) => ListTile(
                title: Text('${v['course_code']} • ${v['score_out_of_10']}/10'),
                subtitle: Text('${v['num_questions']} questions'),
                // @button Viva: user tap action
                onTap: () {
                  setState(() {
                    _courseCtrl.text = v['course_code']?.toString() ?? '';
                    _scoreOutOf10 = (v['score_out_of_10'] as num?)?.toDouble() ?? 0.0;
                    _turns = (v['turns_json'] as List? ?? const <dynamic>[])
                        .whereType<Map<dynamic, dynamic>>()
                        .map((e) => Map<String, dynamic>.from(e))
                        .toList();
                    _inProgress = false;
                    _completed = true;
                  });
                },
              )),
        ],
      ],
    );
  }
}
