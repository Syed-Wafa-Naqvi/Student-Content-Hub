import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:academia_sync/core/app_core.dart';
import 'package:academia_sync/features/ai/ai_providers.dart';
import 'package:academia_sync/features/ai/models/ai_models.dart';
import 'package:academia_sync/features/ai/presentation/language_picker.dart';
import 'package:academia_sync/features/viewer/presentation/screens/viewer_screen.dart';
import 'package:academia_sync/features/ai/presentation/page_summary_sheet.dart';

// @screen Study Studio: AIStudyStudioSheet widget
class AIStudyStudioSheet extends ConsumerStatefulWidget {
  final Map<String, dynamic> resource;
  final int initialTab;
  final void Function(Map<String, dynamic> resource)? onOpenTutor;

  const AIStudyStudioSheet({
    super.key,
    required this.resource,
    this.initialTab = 0,
    this.onOpenTutor,
  });

  @override
  ConsumerState<AIStudyStudioSheet> createState() => _AIStudyStudioSheetState();
}

class _AIStudyStudioSheetState extends ConsumerState<AIStudyStudioSheet> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  StudyLanguage _language = StudyLanguage.english;
  final _customLangCtrl = TextEditingController();

  ResourceContentData? _docContent;
  bool _loadingDoc = true;
  String? _docError;

  // Tab states
  SummaryResult? _summary;
  String? _prerequisites;
  bool _loadingSummary = false;

  List<FlashcardItem> _flashcards = [];
  int _flashcardIdx = 0;
  bool _showFlashcardBack = false;
  bool _loadingFlashcards = false;

  MindMapNode? _mindMap;
  bool _loadingMindMap = false;

  // Practice Quiz inside Studio
  bool _trackWeakTopics = false;
  List<QuizQuestion> _quizQuestions = [];
  int? _savedQuizId;
  final Map<String, TextEditingController> _shortAnswerCtrls = {};
  final Map<String, String> _selectedAnswers = {};
  QuizGradeResult? _gradeResult;
  bool _loadingQuiz = false;

  // Translate & Exam Pattern
  String? _translatedText;
  bool _loadingTranslate = false;
  String? _examRadarText;
  bool _loadingRadar = false;
  String _extractionMethod = 'native';

  int get _resourceId => (widget.resource['id'] as num?)?.toInt() ?? 0;
  String get _title => widget.resource['title']?.toString() ?? 'Study Document';
  String get _courseCode => widget.resource['course_code']?.toString() ?? 'GEN101';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this, initialIndex: widget.initialTab.clamp(0, 4));
    _bootstrapContent();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _customLangCtrl.dispose();
    for (final c in _shortAnswerCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _bootstrapContent() async {
    setState(() {
      _loadingDoc = true;
      _docError = null;
    });
    try {
      final repo = ref.read(aiRepositoryProvider);
      final content = await repo.fetchResourceContent(_resourceId);
      _extractionMethod = content.extractionMethod;
      final artifacts = await repo.fetchArtifacts(_resourceId, language: _language.code);

      SummaryResult? loadedSummary;
      List<FlashcardItem> loadedCards = [];
      MindMapNode? loadedMap;
      String? loadedPrereq;
      String? loadedTrans;

      for (final art in artifacts) {
        final type = art['artifact_type']?.toString();
        final text = art['content_text']?.toString() ?? '';
        final jsonMap = art['content_json'] is Map ? Map<String, dynamic>.from(art['content_json'] as Map) : <String, dynamic>{};
        if (type == 'summary' && loadedSummary == null) {
          loadedSummary = SummaryResult(
            summary: text,
            takeaways: (jsonMap['takeaways'] as List? ?? []).map((e) => e.toString()).toList(),
            selfCheckQuestion: jsonMap['self_check_question']?.toString() ?? '',
          );
        } else if (type == 'flashcards' && loadedCards.isEmpty) {
          final raw = jsonMap['flashcards'] as List? ?? [];
          loadedCards = raw.whereType<Map<String, dynamic>>().map(FlashcardItem.fromJson).toList();
        } else if (type == 'mind_map' && loadedMap == null && jsonMap.isNotEmpty) {
          loadedMap = MindMapNode.fromJson(jsonMap);
        } else if (type == 'prerequisites' && loadedPrereq == null) {
          loadedPrereq = text;
        } else if (type == 'translation' && loadedTrans == null) {
          loadedTrans = text;
        }
      }

      if (mounted) {
        setState(() {
          _docContent = content;
          _summary = loadedSummary;
          _flashcards = loadedCards;
          _mindMap = loadedMap;
          _prerequisites = loadedPrereq;
          _translatedText = loadedTrans;
          _loadingDoc = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _docError = extractApiErrorMessage(e, fallback: 'Unable to load document content.');
          _loadingDoc = false;
        });
      }
    }
  }

  String get _sourceText {
    final c = _docContent;
    if (c != null && c.pages.isNotEmpty) {
      return c.pages
          .map((p) => '[Resource ID: ${c.resourceId}, Title: ${c.title}, Page ${p.page}]\n${p.text}')
          .join('\n\n');
    }
    final text = c?.fullText.trim() ?? '';
    if (text.isNotEmpty) {
      return '[Resource ID: $_resourceId, Title: $_title, Page 1]\n$text';
    }
    return 'Title: $_title\nCourse: $_courseCode\nDescription: ${widget.resource['description'] ?? ''}';
  }

  Future<void> _generateSummary() async {
    setState(() => _loadingSummary = true);
    try {
      final ai = ref.read(vaultAiServiceProvider);
      final repo = ref.read(aiRepositoryProvider);
      final res = await ai.summarizeDocument(
        documentTitle: _title,
        courseCode: _courseCode,
        documentText: _sourceText,
        language: _language,
        customLanguage: _customLangCtrl.text.trim(),
      );
      await repo.saveArtifact(
        resourceId: _resourceId,
        artifactType: 'summary',
        language: _language.code,
        title: _title,
        contentText: res.summary,
        contentJson: res.toJson(),
      );
      if (mounted) setState(() => _summary = res);
    } catch (e) {
      _showErr(e);
    } finally {
      if (mounted) setState(() => _loadingSummary = false);
    }
  }

  Future<void> _checkPrerequisites() async {
    setState(() => _loadingSummary = true);
    try {
      final ai = ref.read(vaultAiServiceProvider);
      final repo = ref.read(aiRepositoryProvider);
      final res = await ai.checkPrerequisites(
        documentTitle: _title,
        courseCode: _courseCode,
        documentText: _sourceText,
        language: _language,
        customLanguage: _customLangCtrl.text.trim(),
      );
      await repo.saveArtifact(
        resourceId: _resourceId,
        artifactType: 'prerequisites',
        language: _language.code,
        title: '$_title Prerequisites',
        contentText: res,
      );
      if (mounted) setState(() => _prerequisites = res);
    } catch (e) {
      _showErr(e);
    } finally {
      if (mounted) setState(() => _loadingSummary = false);
    }
  }

  Future<void> _generateFlashcards() async {
    setState(() => _loadingFlashcards = true);
    try {
      final ai = ref.read(vaultAiServiceProvider);
      final repo = ref.read(aiRepositoryProvider);
      final cards = await ai.generateFlashcards(
        documentTitle: _title,
        courseCode: _courseCode,
        documentText: _sourceText,
        language: _language,
        customLanguage: _customLangCtrl.text.trim(),
      );
      await repo.saveArtifact(
        resourceId: _resourceId,
        artifactType: 'flashcards',
        language: _language.code,
        title: '$_title Flashcards',
        contentJson: {'flashcards': cards.map((c) => c.toJson()).toList()},
      );
      if (mounted) {
        setState(() {
          _flashcards = cards;
          _flashcardIdx = 0;
          _showFlashcardBack = false;
        });
      }
    } catch (e) {
      _showErr(e);
    } finally {
      if (mounted) setState(() => _loadingFlashcards = false);
    }
  }

  Future<void> _generateMindMap() async {
    setState(() => _loadingMindMap = true);
    try {
      final ai = ref.read(vaultAiServiceProvider);
      final repo = ref.read(aiRepositoryProvider);
      final map = await ai.generateMindMap(
        documentTitle: _title,
        courseCode: _courseCode,
        documentText: _sourceText,
        language: _language,
        customLanguage: _customLangCtrl.text.trim(),
      );
      await repo.saveArtifact(
        resourceId: _resourceId,
        artifactType: 'mind_map',
        language: _language.code,
        title: '$_title Mind Map',
        contentJson: map.toJson(),
      );
      if (mounted) setState(() => _mindMap = map);
    } catch (e) {
      _showErr(e);
    } finally {
      if (mounted) setState(() => _loadingMindMap = false);
    }
  }

  Future<void> _generateQuiz() async {
    setState(() {
      _loadingQuiz = true;
      _gradeResult = null;
      _selectedAnswers.clear();
    });
    try {
      final ai = ref.read(vaultAiServiceProvider);
      final repo = ref.read(aiRepositoryProvider);
      final questions = await ai.generatePracticeQuiz(
        topicOrTitle: _title,
        courseCode: _courseCode,
        sourceText: _sourceText,
        language: _language,
        customLanguage: _customLangCtrl.text.trim(),
      );
      final saved = await repo.saveQuiz(
        resourceId: _resourceId,
        courseCode: _courseCode,
        title: '$_title Practice Test',
        language: _language.code,
        trackWeakTopics: _trackWeakTopics,
        questions: questions,
      );
      for (final c in _shortAnswerCtrls.values) {
        c.dispose();
      }
      _shortAnswerCtrls.clear();
      for (final q in questions) {
        if (q.type == 'short') {
          _shortAnswerCtrls[q.id] = TextEditingController();
        }
      }
      if (mounted) {
        setState(() {
          _quizQuestions = questions;
          _savedQuizId = (saved['id'] as num?)?.toInt();
        });
      }
    } catch (e) {
      _showErr(e);
    } finally {
      if (mounted) setState(() => _loadingQuiz = false);
    }
  }

  Future<void> _submitQuiz() async {
    if (_quizQuestions.isEmpty) return;
    setState(() => _loadingQuiz = true);
    try {
      final answers = <String, String>{};
      for (final q in _quizQuestions) {
        if (q.type == 'short') {
          answers[q.id] = _shortAnswerCtrls[q.id]?.text.trim() ?? '';
        } else {
          answers[q.id] = _selectedAnswers[q.id] ?? '';
        }
      }
      final ai = ref.read(vaultAiServiceProvider);
      final repo = ref.read(aiRepositoryProvider);
      final grade = await ai.gradeQuizAttempt(
        questions: _quizQuestions,
        userAnswers: answers,
        language: _language,
        customLanguage: _customLangCtrl.text.trim(),
      );
      if (_savedQuizId != null) {
        await repo.submitQuizAttempt(
          quizId: _savedQuizId!,
          answers: answers,
          gradeResult: grade,
          trackWeakTopics: _trackWeakTopics,
        );
      }
      if (mounted) setState(() => _gradeResult = grade);
    } catch (e) {
      _showErr(e);
    } finally {
      if (mounted) setState(() => _loadingQuiz = false);
    }
  }

  Future<void> _translateMaterial() async {
    setState(() => _loadingTranslate = true);
    try {
      final ai = ref.read(vaultAiServiceProvider);
      final repo = ref.read(aiRepositoryProvider);
      final out = await ai.translateOrExplain(
        title: _title,
        content: _sourceText,
        targetLanguage: _language,
        customLanguage: _customLangCtrl.text.trim(),
      );
      await repo.saveArtifact(
        resourceId: _resourceId,
        artifactType: 'translation',
        language: _language.code,
        title: '$_title (${_language.shortLabel})',
        contentText: out,
      );
      if (mounted) setState(() => _translatedText = out);
    } catch (e) {
      _showErr(e);
    } finally {
      if (mounted) setState(() => _loadingTranslate = false);
    }
  }

  Future<void> _analyzeCoursePattern() async {
    setState(() => _loadingRadar = true);
    try {
      final repo = ref.read(aiRepositoryProvider);
      final ai = ref.read(vaultAiServiceProvider);
      final ctxData = await repo.fetchCoursePastPapersContext(_courseCode);
      final items = (ctxData['resources'] as List? ?? []).whereType<Map<String, dynamic>>().toList();
      final radar = await ai.analyzeExamPattern(
        courseCode: _courseCode,
        resourcesContext: items,
        language: _language,
        customLanguage: _customLangCtrl.text.trim(),
      );
      await repo.saveCourseExamPattern(
        courseCode: _courseCode,
        language: _language.code,
        contentText: radar,
      );
      if (mounted) setState(() => _examRadarText = radar);
    } catch (e) {
      _showErr(e);
    } finally {
      if (mounted) setState(() => _loadingRadar = false);
    }
  }

  void _showErr(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(formatUserFacingAIError(e, contextTag: 'StudyStudio')),
        // @color Study Studio: UI color styling
        backgroundColor: Colors.red.shade700,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: MediaQuery.of(context).size.height * 0.90,
      decoration: BoxDecoration(
        // @color Study Studio: UI color styling
        color: isDark ? VaultColors.darkBackground : VaultColors.cream,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 6),
            width: 44,
            height: 4,
            // @color Study Studio: UI color styling
            decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(10)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                // @color Study Studio: UI color styling
                const Icon(Icons.auto_awesome_rounded, color: VaultColors.terracotta),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('AI Study Studio', style: TextStyle(fontFamily: 'serif', fontSize: 19, fontWeight: FontWeight.bold)),
                      if (_extractionMethod == 'ai_ocr') ...[
                        const SizedBox(height: 2),
                        const Text(
                          'Text read by AI from handwriting',
                          // @color Study Studio: UI color styling
                          style: TextStyle(fontSize: 11.5, color: VaultColors.terracotta, fontWeight: FontWeight.w600),
                        ),
                      ],
                      Text(
                        '$_courseCode • $_title',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        // @color Study Studio: UI color styling
                        style: const TextStyle(fontSize: 12, color: VaultColors.mutedText),
                      ),
                    ],
                  ),
                ),
                if ((_docContent?.totalPages ?? 0) > 1)
                  TextButton.icon(
                    // @button Study Studio: user tap action
                    onPressed: () {
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        // @color Study Studio: UI color styling
                        backgroundColor: Colors.transparent,
                        builder: (_) => PageSummarySheet(
                          resourceId: _resourceId,
                          title: _title,
                          courseCode: _courseCode,
                          initialPage: 1,
                          totalPagesHint: _docContent?.totalPages ?? 1,
                        ),
                      );
                    },
                    icon: const Icon(Icons.find_in_page_outlined, size: 16),
                    label: const Text('Page Summary', style: TextStyle(fontSize: 12)),
                  ),
                if (widget.onOpenTutor != null)
                  IconButton(
                    tooltip: 'Open in 24/7 Course Tutor',
                    // @color Study Studio: UI color styling
                    icon: const Icon(Icons.psychology_alt_rounded, color: VaultColors.forestGreen),
                    // @button Study Studio: user tap action
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onOpenTutor!(widget.resource);
                    },
                  ),
                // @button Study Studio: user tap action
                IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: StudyLanguageSelector(
              selected: _language,
              customController: _customLangCtrl,
              onChanged: (lang) => setState(() => _language = lang),
            ),
          ),
          const SizedBox(height: 6),
          TabBar(
            controller: _tabController,
            isScrollable: true,
            // @color Study Studio: UI color styling
            labelColor: VaultColors.terracotta,
            // @color Study Studio: UI color styling
            indicatorColor: VaultColors.terracotta,
            tabs: const [
              Tab(text: 'Summary'),
              Tab(text: 'Flashcards'),
              Tab(text: 'Mind Map'),
              Tab(text: 'Practice Quiz'),
              Tab(text: 'Translate'),
            ],
          ),
          Expanded(
            child: _loadingDoc
                // @color Study Studio: UI color styling
                ? const Center(child: CircularProgressIndicator(color: VaultColors.terracotta))
                : _docError != null
                    ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_docError!)))
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildSummaryTab(isDark),
                          _buildFlashcardsTab(isDark),
                          _buildMindMapTab(isDark),
                          _buildQuizTab(isDark),
                          _buildTranslateTab(isDark),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryTab(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                // @color Study Studio: UI color styling
                style: ElevatedButton.styleFrom(backgroundColor: VaultColors.terracotta, foregroundColor: Colors.white),
                // @button Study Studio: user tap action
                onPressed: _loadingSummary ? null : _generateSummary,
                icon: const Icon(Icons.summarize_rounded, size: 18),
                label: Text(_summary == null ? 'Generate Smart Summary' : 'Regenerate Summary'),
              ),
              OutlinedButton.icon(
                // @button Study Studio: user tap action
                onPressed: _loadingSummary ? null : _checkPrerequisites,
                icon: const Icon(Icons.school_outlined, size: 18),
                label: const Text('Prerequisites Check'),
              ),
              OutlinedButton.icon(
                // @button Study Studio: user tap action
                onPressed: _loadingRadar ? null : _analyzeCoursePattern,
                icon: const Icon(Icons.radar_rounded, size: 18),
                label: Text('$_courseCode Exam Radar'),
              ),
            ],
          ),
          if (_loadingSummary || _loadingRadar)
            // @color Study Studio: UI color styling
            const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(color: VaultColors.terracotta))),
          if (_summary != null) ...[
            const SizedBox(height: 14),
            _studioCard(
              isDark: isDark,
              title: 'Concise Summary',
              child: StudyLocalizedText(_summary!.summary, language: _language),
            ),
            if (_summary!.takeaways.isNotEmpty) ...[
              const SizedBox(height: 12),
              _studioCard(
                isDark: isDark,
                title: 'Key Takeaways',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _summary!.takeaways
                      .map((t) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // @color Study Studio: UI color styling
                                const Text('• ', style: TextStyle(color: VaultColors.terracotta, fontWeight: FontWeight.bold)),
                                Expanded(child: StudyLocalizedText(t, language: _language, style: const TextStyle(fontSize: 13.5))),
                              ],
                            ),
                          ))
                      .toList(),
                ),
              ),
            ],
          ],
          if (_prerequisites != null) ...[
            const SizedBox(height: 12),
            _studioCard(
              isDark: isDark,
              title: 'What Should You Know First?',
              child: StudyLocalizedText(_prerequisites!, language: _language),
            ),
          ],
          if (_examRadarText != null) ...[
            const SizedBox(height: 12),
            _studioCard(
              isDark: isDark,
              title: '$_courseCode High-Yield Exam Radar',
              child: StudyLocalizedText(_examRadarText!, language: _language),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFlashcardsTab(bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton.icon(
            // @color Study Studio: UI color styling
            style: ElevatedButton.styleFrom(backgroundColor: VaultColors.terracotta, foregroundColor: Colors.white),
            // @button Study Studio: user tap action
            onPressed: _loadingFlashcards ? null : _generateFlashcards,
            icon: const Icon(Icons.style_rounded, size: 18),
            label: Text(_flashcards.isEmpty ? 'Generate Flashcards' : 'Regenerate Flashcards'),
          ),
          const SizedBox(height: 16),
          if (_loadingFlashcards)
            // @color Study Studio: UI color styling
            const Expanded(child: Center(child: CircularProgressIndicator(color: VaultColors.terracotta)))
          else if (_flashcards.isEmpty)
            const Expanded(child: Center(child: Text('Tap "Generate Flashcards" to turn this note into active recall cards.')))
          else
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // @color Study Studio: UI color styling
                  Text('Card ${_flashcardIdx + 1} of ${_flashcards.length} (Tap card to flip)', style: const TextStyle(color: VaultColors.mutedText, fontSize: 12)),
                  const SizedBox(height: 12),
                  Expanded(
                    child: GestureDetector(
                      // @button Study Studio: user tap action
                      onTap: () => setState(() => _showFlashcardBack = !_showFlashcardBack),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: _showFlashcardBack
                              // @color Study Studio: UI color styling
                              ? VaultColors.forestGreen.withValues(alpha: 0.14)
                              // @color Study Studio: UI color styling
                              : (isDark ? VaultColors.darkCard : VaultColors.creamCard),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            // @color Study Studio: UI color styling
                            color: _showFlashcardBack ? VaultColors.forestGreen : VaultColors.terracotta.withValues(alpha: 0.4),
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _showFlashcardBack ? 'ANSWER' : 'QUESTION / TERM',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.2,
                                    // @color Study Studio: UI color styling
                                    color: _showFlashcardBack ? VaultColors.forestGreen : VaultColors.terracotta,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                StudyLocalizedText(
                                  _showFlashcardBack ? _flashcards[_flashcardIdx].back : _flashcards[_flashcardIdx].front,
                                  language: _language,
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.45),
                                ),
                                if (_flashcards[_flashcardIdx].sourceResourceId != null &&
                                    _flashcards[_flashcardIdx].sourcePage != null) ...[
                                  const SizedBox(height: 10),
                                  ActionChip(
                                    label: Text(
                                      'From: ${_flashcards[_flashcardIdx].sourceResourceTitle ?? 'Document'} – page ${_flashcards[_flashcardIdx].sourcePage}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    // @button Study Studio: user tap action
                                    onPressed: () async {
                                      final card = _flashcards[_flashcardIdx];
                                      final resId = card.sourceResourceId!;
                                      try {
                                        // @api Study Studio: backend API request
                                        final resp = await ref.read(dioProvider).get<dynamic>('/resources/$resId/');
                                        if (resp.data is Map && mounted) {
                                          final res = Map<String, dynamic>.from(resp.data as Map<dynamic, dynamic>);
                                          final rawUrl = (res['file_url'] ?? res['file'])?.toString() ?? '';
                                          if (rawUrl.isNotEmpty) {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute<void>(
                                                builder: (_) => ViewerScreen(
                                                  fileUrl: resolveMediaUrl(rawUrl.trim()),
                                                  title: card.sourceResourceTitle ?? 'Document',
                                                  resourceId: resId,
                                                  initialPage: card.sourcePage,
                                                  dio: ref.read(dioProvider),
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                      } catch (_) {}
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_rounded),
                        // @button Study Studio: user tap action
                        onPressed: _flashcardIdx > 0
                            ? () => setState(() {
                                  _flashcardIdx--;
                                  _showFlashcardBack = false;
                                })
                            : null,
                      ),
                      ElevatedButton(
                        // @button Study Studio: user tap action
                        onPressed: () => setState(() => _showFlashcardBack = !_showFlashcardBack),
                        child: Text(_showFlashcardBack ? 'Show Question' : 'Flip Answer'),
                      ),
                      IconButton(
                        icon: const Icon(Icons.arrow_forward_ios_rounded),
                        // @button Study Studio: user tap action
                        onPressed: _flashcardIdx < _flashcards.length - 1
                            ? () => setState(() {
                                  _flashcardIdx++;
                                  _showFlashcardBack = false;
                                })
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMindMapTab(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton.icon(
            // @color Study Studio: UI color styling
            style: ElevatedButton.styleFrom(backgroundColor: VaultColors.terracotta, foregroundColor: Colors.white),
            // @button Study Studio: user tap action
            onPressed: _loadingMindMap ? null : _generateMindMap,
            icon: const Icon(Icons.account_tree_rounded, size: 18),
            label: Text(_mindMap == null ? 'Generate Mind Map' : 'Regenerate Mind Map'),
          ),
          const SizedBox(height: 16),
          if (_loadingMindMap)
            // @color Study Studio: UI color styling
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: VaultColors.terracotta)))
          else if (_mindMap == null)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Generate a visual concept map for this resource.')))
          else
            _buildMindMapNodeWidget(_mindMap!, 0, isDark),
        ],
      ),
    );
  }

  Widget _buildMindMapNodeWidget(MindMapNode node, int depth, bool isDark) {
    // @color Study Studio: UI color styling
    final palette = [VaultColors.terracotta, VaultColors.forestGreen, VaultColors.amberOrange, Colors.blueGrey];
    final color = palette[depth % palette.length];
    return Container(
      margin: EdgeInsets.only(left: depth * 14.0, bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        // @color Study Studio: UI color styling
        color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.45), width: depth == 0 ? 1.8 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(depth == 0 ? Icons.hub_rounded : Icons.subdirectory_arrow_right_rounded, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  node.label,
                  style: TextStyle(fontWeight: depth <= 1 ? FontWeight.bold : FontWeight.w500, fontSize: depth == 0 ? 16 : 14),
                ),
              ),
            ],
          ),
          if (node.children.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...node.children.map((c) => _buildMindMapNodeWidget(c, depth + 1, isDark)),
          ],
        ],
      ),
    );
  }

  Widget _buildQuizTab(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Track my weak topics', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            subtitle: const Text('Off by default — enabled only if you ask the AI to track missed topics.', style: TextStyle(fontSize: 12)),
            value: _trackWeakTopics,
            // @color Study Studio: UI color styling
            activeTrackColor: VaultColors.forestGreen.withValues(alpha: 0.5),
            // @color Study Studio: UI color styling
            activeThumbColor: VaultColors.forestGreen,
            onChanged: (v) => setState(() => _trackWeakTopics = v),
          ),
          ElevatedButton.icon(
            // @color Study Studio: UI color styling
            style: ElevatedButton.styleFrom(backgroundColor: VaultColors.terracotta, foregroundColor: Colors.white),
            // @button Study Studio: user tap action
            onPressed: _loadingQuiz ? null : _generateQuiz,
            icon: const Icon(Icons.quiz_rounded, size: 18),
            label: Text(_quizQuestions.isEmpty ? 'Generate Practice Test' : 'Generate New Test'),
          ),
          if (_loadingQuiz)
            // @color Study Studio: UI color styling
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: VaultColors.terracotta))),
          if (_quizQuestions.isNotEmpty) ...[
            const SizedBox(height: 14),
            ..._quizQuestions.map((q) {
              final fb = _gradeResult?.perQuestion.where((p) => p.questionId == q.id).firstOrNull;
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  // @color Study Studio: UI color styling
                  color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: fb == null
                        // @color Study Studio: UI color styling
                        ? (isDark ? VaultColors.darkBorder : Colors.black12)
                        // @color Study Studio: UI color styling
                        : (fb.isCorrect ? VaultColors.forestGreen : Colors.red),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${q.id}. ${q.question}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    if (q.type == 'mcq' && q.options.isNotEmpty)
                      ...q.options.map((opt) {
                        final selected = _selectedAnswers[q.id] == opt;
                        return InkWell(
                          // @button Study Studio: user tap action
                          onTap: () => setState(() => _selectedAnswers[q.id] = opt),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              // @color Study Studio: UI color styling
                              color: selected ? VaultColors.terracotta.withValues(alpha: 0.16) : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              // @color Study Studio: UI color styling
                              border: Border.all(color: selected ? VaultColors.terracotta : Colors.grey.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  selected ? Icons.radio_button_checked : Icons.radio_button_off,
                                  size: 18,
                                  // @color Study Studio: UI color styling
                                  color: selected ? VaultColors.terracotta : VaultColors.mutedText,
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(opt, style: const TextStyle(fontSize: 13))),
                              ],
                            ),
                          ),
                        );
                      })
                    else
                      TextField(
                        controller: _shortAnswerCtrls[q.id],
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: 'Write your solution for instant AI feedback...',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    if (fb != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        '${fb.isCorrect ? "Correct" : "Needs Review"}: ${fb.feedback}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          // @color Study Studio: UI color styling
                          color: fb.isCorrect ? VaultColors.forestGreen : Colors.red.shade700,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
            ElevatedButton(
              // @color Study Studio: UI color styling
              style: ElevatedButton.styleFrom(backgroundColor: VaultColors.forestGreen, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              // @button Study Studio: user tap action
              onPressed: _loadingQuiz ? null : _submitQuiz,
              child: const Text('Submit & Get Instant Feedback', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            if (_gradeResult != null) ...[
              const SizedBox(height: 12),
              _studioCard(
                isDark: isDark,
                title: 'Score: ${_gradeResult!.score} / ${_gradeResult!.totalQuestions}',
                child: StudyLocalizedText(_gradeResult!.overallFeedback, language: _language),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildTranslateTab(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Choose English, Roman Urdu, Nastaliq Urdu (اردو), or another language above to translate and simplify this material.',
            // @color Study Studio: UI color styling
            style: TextStyle(fontSize: 13, color: VaultColors.mutedText),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            // @color Study Studio: UI color styling
            style: ElevatedButton.styleFrom(backgroundColor: VaultColors.terracotta, foregroundColor: Colors.white),
            // @button Study Studio: user tap action
            onPressed: _loadingTranslate
                ? null
                : () async {
                    if (_language == StudyLanguage.english) {
                      final picked = await showUrduScriptChoiceDialog(context);
                      if (picked != null) {
                        setState(() => _language = picked);
                        await _translateMaterial();
                      }
                    } else {
                      await _translateMaterial();
                    }
                  },
            icon: const Icon(Icons.translate_rounded, size: 18),
            label: Text('Translate & Explain in ${_language.shortLabel}'),
          ),
          const SizedBox(height: 14),
          if (_loadingTranslate)
            // @color Study Studio: UI color styling
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: VaultColors.terracotta)))
          else if (_translatedText != null)
            _studioCard(
              isDark: isDark,
              title: 'Translation (${_language.shortLabel})',
              child: StudyLocalizedText(_translatedText!, language: _language),
            ),
        ],
      ),
    );
  }

  Widget _studioCard({required bool isDark, required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        // @color Study Studio: UI color styling
        color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
        borderRadius: BorderRadius.circular(18),
        // @color Study Studio: UI color styling
        border: Border.all(color: isDark ? VaultColors.darkBorder : Colors.black.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // @color Study Studio: UI color styling
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: VaultColors.terracotta)),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

