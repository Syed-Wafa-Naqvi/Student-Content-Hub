import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/resource_version.dart';

class VersionHistoryWidget extends ConsumerWidget {
  final List<ResourceVersion> versions;
  final int currentVersionId;
  final ValueChanged<ResourceVersion> onVersionSelected;
  final ValueChanged<ResourceVersion> onDownloadVersion;

  const VersionHistoryWidget({
    super.key,
    required this.versions,
    required this.currentVersionId,
    required this.onVersionSelected,
    required this.onDownloadVersion,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (versions.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16.0),
        child: Text('No version history available for this resource.'),
      );
    }

    // Sort versions descending by version number or creation date
    final sortedVersions = List<ResourceVersion>.from(versions)
      ..sort((a, b) => b.versionNumber.compareTo(a.versionNumber));

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: sortedVersions.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final version = sortedVersions[index];
        final isCurrent = version.id == currentVersionId;
        final formattedDate = DateFormat('MMM d, yyyy • HH:mm')
            .format(version.createdAt);

        return ListTile(
          leading: CircleAvatar(
            backgroundColor: isCurrent
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.surfaceContainerHighest,
            foregroundColor: isCurrent
                ? Theme.of(context).colorScheme.onPrimary
                : Theme.of(context).colorScheme.onSurfaceVariant,
            child: Text('v${version.versionNumber}'),
          ),
          title: Row(
            children: [
              Text(
                'Version ${version.versionNumber}',
                style: TextStyle(
                  fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              if (isCurrent) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Active',
                    style: TextStyle(
                      fontSize: 10,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(
                version.changelog.isNotEmpty
                    ? version.changelog
                    : 'No changelog provided',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 13,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                formattedDate,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.outline,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          trailing: IconButton(
            icon: const Icon(Icons.download_rounded),
            tooltip: 'Download this version',
            onPressed: () => onDownloadVersion(version),
          ),
          onTap: () => onVersionSelected(version),
        );
      },
    );
  }
}