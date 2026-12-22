import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:academia_sync/core/app_core.dart';
import 'package:academia_sync/features/ai/ai_providers.dart';

// @screen Admin AI Panel: AdminAIPanel widget
class AdminAIPanel extends ConsumerStatefulWidget {
  final VoidCallback onCatalogUpdated;

  const AdminAIPanel({super.key, required this.onCatalogUpdated});

  @override
  ConsumerState<AdminAIPanel> createState() => _AdminAIPanelState();
}

class _AdminAIPanelState extends ConsumerState<AdminAIPanel> {
  List<Map<String, dynamic>> _moderationItems = [];
  List<Map<String, dynamic>> _auditItems = [];
  List<Map<String, dynamic>> _errorLogs = [];
  List<Map<String, dynamic>> _weakTopics = [];
  bool _loadingModeration = false;
  bool _loadingAudit = false;
  bool _loadingErrorLogs = false;
  bool _loadingWeakTopics = false;
  bool _weakTopicsLoaded = false;
  final _weakTopicCourseCtrl = TextEditingController();
  final Set<int> _busyReports = {};
  final Set<int> _busyResources = {};

  Future<void> _loadErrorLogs() async {
    setState(() => _loadingErrorLogs = true);
    try {
      final logs = await ref.read(aiRepositoryProvider).fetchAdminErrorLogs();
      if (mounted) {
        setState(() => _errorLogs = logs);
        if (logs.isEmpty) {
          _showMsg('No AI error logs recorded.');
        }
      }
    } catch (e) {
      _showMsg(formatUserFacingAIError(e, contextTag: 'AdminErrorLogs'));
    } finally {
      if (mounted) setState(() => _loadingErrorLogs = false);
    }
  }

  Future<void> _loadWeakTopics() async {
    setState(() => _loadingWeakTopics = true);
    try {
      final code = _weakTopicCourseCtrl.text.trim();
      // @api Admin AI Panel: backend API request
      final res = await ref.read(dioProvider).get<dynamic>(
            'ai/admin/weak-topics/',
            queryParameters: code.isNotEmpty ? {'course_code': code} : null,
          );
      final list = (res.data is Map ? res.data['items'] : const <dynamic>[]) as List? ?? const <dynamic>[];
      if (mounted) {
        setState(() {
          _weakTopics = list.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
          _weakTopicsLoaded = true;
        });
      }
    } catch (e) {
      _showMsg('Error loading weak topics: $e');
    } finally {
      if (mounted) setState(() => _loadingWeakTopics = false);
    }
  }

  Future<void> _loadModerationContext() async {
    setState(() => _loadingModeration = true);
    try {
      final items = await ref.read(aiRepositoryProvider).fetchAdminModerationContext();
      if (mounted) setState(() => _moderationItems = items);
    } catch (e) {
      _showMsg(formatUserFacingAIError(e, contextTag: 'AdminModerationContext'));
    } finally {
      if (mounted) setState(() => _loadingModeration = false);
    }
  }

  Future<void> _analyzeReport(Map<String, dynamic> item) async {
    final repId = (item['report_id'] as num).toInt();
    final resMeta = item['resource'] is Map ? item['resource'] as Map<String, dynamic> : <String, dynamic>{};
    setState(() => _busyReports.add(repId));
    try {
      final ai = ref.read(vaultAiServiceProvider);
      final repo = ref.read(aiRepositoryProvider);
      final triage = await ai.analyzeReportForAdmin(
        reason: item['reason']?.toString() ?? 'other',
        reportDetails: item['details']?.toString() ?? '',
        resourceTitle: resMeta['title']?.toString() ?? 'Resource',
        courseCode: resMeta['course_code']?.toString() ?? '',
        textExcerpt: item['text_excerpt']?.toString() ?? '',
      );
      await repo.saveAdminReportInsight(reportId: repId, triage: triage, applyNote: true);
      await _loadModerationContext();
      _showMsg('AI triage saved for Report #$repId.');
    } catch (e) {
      _showMsg(formatUserFacingAIError(e, contextTag: 'AdminReportTriage'));
    } finally {
      if (mounted) setState(() => _busyReports.remove(repId));
    }
  }

  Future<void> _loadCatalogAudit() async {
    setState(() => _loadingAudit = true);
    try {
      final items = await ref.read(aiRepositoryProvider).fetchAdminCatalogAuditContext();
      if (mounted) setState(() => _auditItems = items);
    } catch (e) {
      _showMsg(formatUserFacingAIError(e, contextTag: 'AdminCatalogAuditContext'));
    } finally {
      if (mounted) setState(() => _loadingAudit = false);
    }
  }

  Future<void> _auditResource(Map<String, dynamic> item) async {
    final resMeta = Map<String, dynamic>.from(item['resource'] as Map);
    final resId = (resMeta['id'] as num).toInt();
    setState(() => _busyResources.add(resId));
    try {
      final ai = ref.read(vaultAiServiceProvider);
      final repo = ref.read(aiRepositoryProvider);
      final suggestion = await ai.auditResourceMetadataForAdmin(
        resourceMeta: resMeta,
        textExcerpt: item['text_excerpt']?.toString() ?? '',
      );
      await repo.saveAdminCatalogAudit(resourceId: resId, suggestion: suggestion);
      await _loadCatalogAudit();
      _showMsg('Metadata audit completed for ${resMeta['title']}.');
    } catch (e) {
      _showMsg(formatUserFacingAIError(e, contextTag: 'AdminCatalogAudit'));
    } finally {
      if (mounted) setState(() => _busyResources.remove(resId));
    }
  }

  Future<void> _applyAuditFix(int resourceId) async {
    setState(() => _busyResources.add(resourceId));
    try {
      await ref.read(aiRepositoryProvider).applyAdminCatalogAudit(resourceId);
      await _loadCatalogAudit();
      widget.onCatalogUpdated();
      _showMsg('Metadata fix applied to catalog!');
    } catch (e) {
      _showMsg(formatUserFacingAIError(e, contextTag: 'AdminApplyAuditFix'));
    } finally {
      if (mounted) setState(() => _busyResources.remove(resourceId));
    }
  }

  void _showMsg(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        // @color Admin AI Panel: UI color styling
        color: isDark ? VaultColors.darkCard : VaultColors.creamCard,
        borderRadius: BorderRadius.circular(18),
        // @color Admin AI Panel: UI color styling
        border: Border.all(color: VaultColors.terracotta.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              // @color Admin AI Panel: UI color styling
              Icon(Icons.auto_awesome_rounded, color: VaultColors.terracotta, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Admin AI Moderation & Catalog Audit',
                  style: TextStyle(fontFamily: 'serif', fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                // @color Admin AI Panel: UI color styling
                style: ElevatedButton.styleFrom(backgroundColor: VaultColors.terracotta, foregroundColor: Colors.white),
                // @button Admin AI Panel: user tap action
                onPressed: _loadingModeration ? null : _loadModerationContext,
                icon: const Icon(Icons.policy_outlined, size: 16),
                label: const Text('Load AI Report Triage', style: TextStyle(fontSize: 12)),
              ),
              OutlinedButton.icon(
                // @button Admin AI Panel: user tap action
                onPressed: _loadingAudit ? null : _loadCatalogAudit,
                icon: const Icon(Icons.fact_check_outlined, size: 16),
                label: const Text('Load Catalog Audit', style: TextStyle(fontSize: 12)),
              ),
              OutlinedButton.icon(
                // @button Admin AI Panel: user tap action
                onPressed: _loadingErrorLogs ? null : _loadErrorLogs,
                icon: const Icon(Icons.bug_report_outlined, size: 16),
                label: const Text('Load AI Error Logs', style: TextStyle(fontSize: 12)),
              ),
              OutlinedButton.icon(
                // @button Admin AI Panel: user tap action
                onPressed: _loadingWeakTopics ? null : _loadWeakTopics,
                icon: const Icon(Icons.analytics_outlined, size: 16),
                label: const Text('Weak-Topic Report', style: TextStyle(fontSize: 12)),
              ),
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _weakTopicCourseCtrl,
                  decoration: const InputDecoration(isDense: true, hintText: 'Course', border: OutlineInputBorder()),
                  onSubmitted: (_) => _loadWeakTopics(),
                ),
              ),
            ],
          ),
          if (_loadingModeration || _loadingAudit || _loadingErrorLogs)
            const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
          if (_moderationItems.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Pending Reports AI Triage', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            ..._moderationItems.map((item) {
              final repId = (item['report_id'] as num).toInt();
              final resMeta = item['resource'] as Map<String, dynamic>? ?? {};
              final insight = item['insight'] as Map<String, dynamic>?;
              final busy = _busyReports.contains(repId);
              return Card(
                // @color Admin AI Panel: UI color styling
                color: isDark ? VaultColors.darkBackground : VaultColors.softPeach.withValues(alpha: 0.45),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Report #$repId (${item['reason']}) — ${resMeta['title'] ?? ''}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                          ElevatedButton(
                            // @button Admin AI Panel: user tap action
                            onPressed: busy ? null : () => _analyzeReport(item),
                            child: Text(busy ? 'Analyzing...' : (insight == null ? 'Analyze AI' : 'Re-run AI'), style: const TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                      if (insight != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Severity: ${insight['severity']} • Action: ${insight['recommended_action']}',
                          // @color Admin AI Panel: UI color styling
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: VaultColors.terracotta),
                        ),
                        const SizedBox(height: 3),
                        Text(insight['summary']?.toString() ?? '', style: const TextStyle(fontSize: 12)),
                      ],
                    ],
                  ),
                ),
              );
            }),
          ],
          if (_auditItems.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Catalog Metadata Audit (Detect Mismatched Departments/Semesters)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            ..._auditItems.take(10).map((item) {
              final resMeta = item['resource'] as Map<String, dynamic>? ?? {};
              final resId = (resMeta['id'] as num).toInt();
              final insight = item['insight'] as Map<String, dynamic>?;
              final busy = _busyResources.contains(resId);
              return Card(
                // @color Admin AI Panel: UI color styling
                color: isDark ? VaultColors.darkBackground : VaultColors.softPeach.withValues(alpha: 0.45),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${resMeta['course_code'] ?? ''} • ${resMeta['title'] ?? ''}\nCurrent: ${resMeta['department']} / ${resMeta['semester']}',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                            ),
                          ),
                          ElevatedButton(
                            // @button Admin AI Panel: user tap action
                            onPressed: busy ? null : () => _auditResource(item),
                            child: Text(busy ? '...' : 'Audit AI', style: const TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                      if (insight != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Suggested: ${insight['suggested_department']} / ${insight['suggested_semester']} (${insight['suggested_course_code']})',
                          // @color Admin AI Panel: UI color styling
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: VaultColors.forestGreen),
                        ),
                        Text(insight['summary']?.toString() ?? '', style: const TextStyle(fontSize: 12)),
                        if (insight['applied'] != true)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              // @button Admin AI Panel: user tap action
                              onPressed: busy ? null : () => _applyAuditFix(resId),
                              icon: const Icon(Icons.check_circle_outline, size: 16),
                              label: const Text('Apply Metadata Fix', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              );
            }),
          ],
          if (_weakTopicsLoaded && _weakTopics.isEmpty) ...[
            const SizedBox(height: 12),
            // @color Admin AI Panel: UI color styling
            const Text('No topics yet for this course.', style: TextStyle(fontSize: 12.5, color: VaultColors.mutedText)),
          ],
          if (_weakTopics.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Weak-Topic Report (Anonymous, >= 5 students)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            ..._weakTopics.map((wt) => ListTile(
                  dense: true,
                  // @color Admin AI Panel: UI color styling
                  leading: const Icon(Icons.analytics_outlined, size: 18, color: VaultColors.terracotta),
                  title: Text('${wt['course_code']} • ${wt['topic']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  // @color Admin AI Panel: UI color styling
                  trailing: Text('${wt['student_count']} students (${wt['percentage']}%)', style: const TextStyle(fontSize: 12, color: VaultColors.mutedText)),
                )),
          ],
          if (_errorLogs.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Recent AI Error Logs', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            ..._errorLogs.take(15).map((log) {
              final tag = log['context_tag']?.toString() ?? 'VaultAI';
              final plat = log['platform']?.toString() ?? 'unknown';
              final msg = log['error_message']?.toString() ?? '';
              final ts = log['created_at']?.toString() ?? '';
              return Card(
                // @color Admin AI Panel: UI color styling
                color: isDark ? VaultColors.darkBackground : Colors.red.shade50,
                child: ListTile(
                  dense: true,
                  // @color Admin AI Panel: UI color styling
                  leading: const Icon(Icons.error_outline_rounded, color: Colors.red, size: 20),
                  title: Text('$tag • $plat', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                  subtitle: Text(
                    '$msg${ts.isNotEmpty ? '\n$ts' : ''}',
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

