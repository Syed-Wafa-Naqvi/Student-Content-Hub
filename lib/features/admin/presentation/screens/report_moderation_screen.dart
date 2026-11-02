import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/failures.dart';
import '../providers/admin_provider.dart';

class ReportModerationScreen extends ConsumerStatefulWidget {
  const ReportModerationScreen({super.key});

  @override
  ConsumerState<ReportModerationScreen> createState() =>
      _ReportModerationScreenState();
}

class _ReportModerationScreenState
    extends ConsumerState<ReportModerationScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
        () => ref.read(adminControllerProvider.notifier).fetchReports());
  }

  @override
  Widget build(BuildContext context) {
    final adminState = ref.watch(adminControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Report Moderation'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.read(adminControllerProvider.notifier).fetchReports(),
          ),
        ],
      ),
      body: adminState.reportsAsync.when(
        data: (reports) {
          if (reports.isEmpty) {
            return const Center(
              child: Text(
                'No pending reports found.',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              await ref.read(adminControllerProvider.notifier).fetchReports();
            },
            child: ListView.builder(
              itemCount: reports.length,
              padding: const EdgeInsets.all(8.0),
              itemBuilder: (context, index) {
                final report = reports[index];
                return Card(
                  elevation: 2,
                  margin:
                      const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Chip(
                              label: Text(
                                report.reason.name.toUpperCase(),
                                style: const TextStyle(
                                    fontSize: 10, color: Colors.white),
                              ),
                              backgroundColor:
                                  _getReasonColor(report.reason.name),
                            ),
                            Text(
                              _formatDate(report.createdAt),
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Resource ID: ${report.resourceId}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Reported by User ID: ${report.userId}',
                          style: const TextStyle(
                              fontSize: 12, color: Colors.black87),
                        ),
                        if (report.description.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Details: ${report.description}',
                            style: const TextStyle(
                                fontSize: 13, fontStyle: FontStyle.italic),
                          ),
                        ],
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton.icon(
                              icon: const Icon(Icons.delete_outline,
                                  color: Colors.red),
                              label: const Text('Delete Resource',
                                  style: TextStyle(color: Colors.red)),
                              onPressed: adminState.isActionLoading
                                  ? null
                                  : () => _confirmAction(
                                        context,
                                        report.id.toString(),
                                        report.resourceId.toString(),
                                        'delete',
                                      ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              icon: const Icon(Icons.check, size: 16),
                              label: const Text('Dismiss Report'),
                              onPressed: adminState.isActionLoading
                                  ? null
                                  : () => _confirmAction(
                                        context,
                                        report.id.toString(),
                                        report.resourceId.toString(),
                                        'dismiss',
                                      ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) {
          final errorMessage =
              error is Failure ? error.message : 'Failed to load reports.';
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 12),
                  Text(errorMessage, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => ref
                        .read(adminControllerProvider.notifier)
                        .fetchReports(),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Color _getReasonColor(String reason) {
    switch (reason.toLowerCase()) {
      case 'copyright':
        return Colors.red;
      case 'inappropriate':
        return Colors.orange;
      case 'inaccuracy':
      case 'inaccurate':
        return Colors.blueGrey;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(DateTime dateTime) {
    return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')}';
  }

  void _confirmAction(BuildContext context, String reportId,
      String resourceId, String actionType) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title:
            Text(actionType == 'delete' ? 'Delete Resource' : 'Dismiss Report'),
        content: Text(
          actionType == 'delete'
              ? 'Are you sure you want to delete the underlying resource and resolve this report?'
              : 'Are you sure you want to dismiss this report without deleting the resource?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: actionType == 'delete' ? Colors.red : Colors.blue,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              if (actionType == 'delete') {
                ref
                    .read(adminControllerProvider.notifier)
                    .resolveReportAndDeleteResource(reportId, resourceId);
              } else {
                ref
                    .read(adminControllerProvider.notifier)
                    .dismissReport(reportId);
              }
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }
}