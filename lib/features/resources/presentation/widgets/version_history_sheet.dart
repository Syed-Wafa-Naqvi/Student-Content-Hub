import 'package:flutter/material.dart';
import '../../domain/entities/resource_version.dart';

class VersionHistorySheet extends StatelessWidget {
  final int resourceId;
  final List<ResourceVersion> versions;

  const VersionHistorySheet({
    super.key,
    required this.resourceId,
    required this.versions,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Version History',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const Divider(),
          if (versions.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24.0),
              child: Center(child: Text('No versions available.')),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: versions.length,
                itemBuilder: (context, index) {
                  final version = versions[index];
                  return ListTile(
                    leading: CircleAvatar(
                      child: Text('v${version.versionNumber}'),
                    ),
                    title: Text('Version ${version.versionNumber}'),
                    subtitle: Text(
                      version.changelog.isNotEmpty
                          ? version.changelog
                          : 'No notes provided',
                    ),
                    trailing: Text(
                      '${version.createdAt.year}-${version.createdAt.month.toString().padLeft(2, '0')}-${version.createdAt.day.toString().padLeft(2, '0')}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
