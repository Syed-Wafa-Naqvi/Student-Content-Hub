import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:academia_sync/core/app_core.dart';
import 'package:academia_sync/features/ai/ai_providers.dart';
import 'package:academia_sync/features/ai/models/ai_models.dart';
import 'package:academia_sync/features/ai/presentation/language_picker.dart';

// @screen PageSummarySheet: PageSummarySheet widget
class PageSummarySheet extends ConsumerStatefulWidget {
  final int? resourceId;
  final String title;
  final String courseCode;
  final int initialPage;
  final int totalPagesHint;
  final String? inlineTextFallback;

  const PageSummarySheet({
    super.key,
    this.resourceId,
    required this.title,
    required this.courseCode,
    this.initialPage = 1,
    this.totalPagesHint = 1,
    this.inlineTextFallback,
  });

  @override
  ConsumerState<PageSummarySheet> createState() => _PageSummarySheetState();
}

class _PageSummarySheetState extends ConsumerState<PageSummarySheet> {
  StudyLanguage _language = StudyLanguage.english;
  final _customLangCtrl = TextEditingController();
  late int _selectedPage;
  int _totalPages = 1;
  bool _loading = false;
  String? _error;
  SummaryResult? _result;
  bool _fromCache = false;
  ResourceContentData? _docContent;

  @override
  void initState() {
    super.initState();
    _selectedPage = widget.initialPage > 0 ? widget.initialPage : 1;
    _totalPages = widget.totalPagesHint > 0 ? widget.totalPagesHint : 1;
    _loadAndSummarize();
  }

  @override
  void dispose() {
    _customLangCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAndSummarize({bool forceRefresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
      _fromCache = false;
    });

    try {
      final repo = ref.read(aiRepositoryProvider);
      final ai = ref.read(vaultAiServiceProvider);

      // 1. Check cached summary in SQLite first
      if (!forceRefresh && widget.resourceId != null) {
        try {
          final cached = await repo.fetchArtifacts(
            widget.resourceId!,
            artifactType: 'page_summary',
            language: _language.code,
            pageNumber: _selectedPage,
          );
          if (cached.isNotEmpty) {
            final item = cached.first;
            final json = item['content_json'] is Map
                ? Map<String, dynamic>.from(item['content_json'] as Map)
                : <String, dynamic>{};
            final takeaways = json['takeaways'] is List
                ? (json['takeaways'] as List).map((e) => e.toString()).toList()
                : <String>[];
            setState(() {
              _result = SummaryResult(
                summary: item['content_text']?.toString() ?? '',
                takeaways: takeaways,
                selfCheckQuestion: json['self_check_question']?.toString() ?? '',
              );
              _fromCache = true;
              _loading = false;
            });
            return;
          }
        } catch (_) {}
      }

      // 2. Fetch extracted page text from Django
      String pageText = '';
      if (widget.resourceId != null) {
        _docContent ??= await repo.fetchResourceContent(widget.resourceId!);
        if (_docContent!.totalPages > 0) {
          _totalPages = _docContent!.totalPages;
          if (_selectedPage > _totalPages) _selectedPage = _totalPages;
          final match = _docContent!.pages.where((p) => p.page == _selectedPage).toList();
          pageText = match.isNotEmpty ? match.first.text : _docContent!.fullText;
        } else {
          pageText = _docContent!.fullText;
        }
      } else {
        pageText = widget.inlineTextFallback ?? '';
      }

      if (pageText.trim().isEmpty) {
        pageText = 'Document Title: ${widget.title}\nCourse: ${widget.courseCode}\n(No extractable text on this page; provide conceptual guidance based on the document topic.)';
      }

      // 3. Call Firebase AI
      final summary = await ai.summarizePage(
        documentTitle: widget.title,
        courseCode: widget.courseCode,
        pageNumber: _selectedPage,
        pageText: pageText,
        language: _language,
        customLanguage: _customLangCtrl.text.trim(),
      );

      // 4. Persist to SQLite
      if (widget.resourceId != null) {
        try {
          await repo.saveArtifact(
            resourceId: widget.resourceId!,
            artifactType: 'page_summary',
            language: _language.code,
            pageNumber: _selectedPage,
            title: '${widget.title} (Page $_selectedPage)',
            contentText: summary.summary,
            contentJson: summary.toJson(),
          );
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          _result = summary;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = formatUserFacingAIError(e, contextTag: 'PageSummary');
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      decoration: BoxDecoration(
        // @color PageSummarySheet: UI color styling
        color: isDark ? VaultColors.darkBackground : VaultColors.cream,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                // @color PageSummarySheet: UI color styling
                color: Colors.grey.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              // @color PageSummarySheet: UI color styling
              const Icon(Icons.auto_awesome_rounded, color: VaultColors.terracotta),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI Page $_selectedPage Summary',
                      style: const TextStyle(fontFamily: 'serif', fontSize: 19, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      // @color PageSummarySheet: UI color styling
                      style: const TextStyle(fontSize: 12, color: VaultColors.mutedText),
                    ),
                  ],
                ),
              ),
              if (_totalPages > 1) ...[
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded),
                  // @button PageSummarySheet: user tap action
                  onPressed: (!_loading && _selectedPage > 1)
                      ? () {
                          setState(() => _selectedPage--);
                          _loadAndSummarize();
                        }
                      : null,
                ),
                Text('$_selectedPage / $_totalPages', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded),
                  // @button PageSummarySheet: user tap action
                  onPressed: (!_loading && _selectedPage < _totalPages)
                      ? () {
                          setState(() => _selectedPage++);
                          _loadAndSummarize();
                        }
                      : null,
                ),
              ],
              // @button PageSummarySheet: user tap action
              IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: 10),
          StudyLanguageSelector(
            selected: _language,
            customController: _customLangCtrl,
            onChanged: (lang) {
              setState(() => _language = lang);
              if (lang != StudyLanguage.custom) {
                _loadAndSummarize();
              }
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (_fromCache)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    // @color PageSummarySheet: UI color styling
                    color: VaultColors.forestGreen.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Saved in Vault DB',
                    // @color PageSummarySheet: UI color styling
                    style: TextStyle(fontSize: 11, color: VaultColors.forestGreen, fontWeight: FontWeight.bold),
                  ),
                ),
              const Spacer(),
              TextButton.icon(
                // @button PageSummarySheet: user tap action
                onPressed: _loading ? null : () => _loadAndSummarize(forceRefresh: true),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(_language == StudyLanguage.custom ? 'Generate' : 'Regenerate'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // @color PageSummarySheet: UI color styling
                        CircularProgressIndicator(color: VaultColors.terracotta),
                        SizedBox(height: 12),
                        Text('Summarizing page with Firebase AI...'),
                      ],
                    ),
                  )
                : _error != null
                    ? Center(
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          // @color PageSummarySheet: UI color styling
                          style: const TextStyle(color: Colors.red, fontSize: 13),
                        ),
                      )
                    : _result == null
                        ? const Center(child: Text('No summary generated yet.'))
                        : SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    // @color PageSummarySheet: UI color styling
                                    color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      // @color PageSummarySheet: UI color styling
                                      color: isDark ? VaultColors.darkBorder : Colors.black.withValues(alpha: 0.06),
                                    ),
                                  ),
                                  child: StudyLocalizedText(
                                    _result!.summary,
                                    language: _language,
                                  ),
                                ),
                                if (_result!.takeaways.isNotEmpty) ...[
                                  const SizedBox(height: 14),
                                  const Text('Key Takeaways', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                  const SizedBox(height: 8),
                                  ..._result!.takeaways.map(
                                    (point) => Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          // @color PageSummarySheet: UI color styling
                                          const Text('• ', style: TextStyle(color: VaultColors.terracotta, fontWeight: FontWeight.bold)),
                                          Expanded(child: StudyLocalizedText(point, language: _language, style: const TextStyle(fontSize: 13.5))),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                                if (_result!.selfCheckQuestion.isNotEmpty) ...[
                                  const SizedBox(height: 14),
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      // @color PageSummarySheet: UI color styling
                                      color: VaultColors.terracotta.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Quick Self-Check',
                                          // @color PageSummarySheet: UI color styling
                                          style: TextStyle(fontWeight: FontWeight.bold, color: VaultColors.terracotta, fontSize: 13),
                                        ),
                                        const SizedBox(height: 4),
                                        StudyLocalizedText(_result!.selfCheckQuestion, language: _language),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

