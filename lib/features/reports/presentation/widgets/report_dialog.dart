import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/report_notifier.dart';

class ReportDialog extends ConsumerStatefulWidget {
  final int resourceId;

  const ReportDialog({
    super.key,
    required this.resourceId,
  });

  @override
  ConsumerState<ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends ConsumerState<ReportDialog> {
  final _formKey = GlobalKey<FormState>();
  String _selectedReason = 'inaccuracy';
  final _descriptionController = TextEditingController();

  final List<Map<String, String>> _reportReasons = [
    {'value': 'inaccuracy', 'label': 'Inaccurate Information'},
    {'value': 'inappropriate', 'label': 'Inappropriate Content'},
    {'value': 'copyright', 'label': 'Copyright Infringement'},
    {'value': 'other', 'label': 'Other'},
  ];

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  void _submitReport() async {
    if (!_formKey.currentState!.validate()) return;

    final success = await ref
        .read(reportNotifierProvider.notifier)
        .submitReport(
          resourceId: widget.resourceId,
          reason: _selectedReason,
          description: _descriptionController.text.trim(),
        );

    if (mounted) {
      if (success) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Report submitted successfully. Thank you.'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        final errorMessage = ref.read(reportNotifierProvider).error?.toString() ?? 'Failed to submit report';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reportState = ref.watch(reportNotifierProvider);
    final isLoading = reportState.isLoading;

    return AlertDialog(
      title: const Text('Report Resource'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Please select a reason for reporting this resource. Our moderation team will review it shortly.',
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _selectedReason,
                decoration: const InputDecoration(
                  labelText: 'Reason',
                  border: OutlineInputBorder(),
                ),
                items: _reportReasons.map((reason) {
                  return DropdownMenuItem(
                    value: reason['value'],
                    child: Text(reason['label']!),
                  );
                }).toList(),
                onChanged: isLoading
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() {
                            _selectedReason = value;
                          });
                        }
                      },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Additional Details (Optional)',
                  hintText: 'Provide more context...',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
                maxLength: 500,
                enabled: !isLoading,
                validator: (value) {
                  if (value != null && value.length > 500) {
                    return 'Description cannot exceed 500 characters';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: isLoading ? null : _submitReport,
          child: isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Submit Report'),
        ),
      ],
    );
  }
}