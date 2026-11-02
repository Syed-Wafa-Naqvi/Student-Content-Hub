import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../ratings/presentation/widgets/rating_dialog.dart';

class ResourceRatingWidget extends ConsumerWidget {
  final int resourceId;
  final double averageRating;
  final int totalRatings;

  const ResourceRatingWidget({
    super.key,
    required this.resourceId,
    required this.averageRating,
    required this.totalRatings,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ratings & Feedback',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.star, color: Colors.amber, size: 20),
                        const SizedBox(width: 4),
                        Text(
                          averageRating.toStringAsFixed(1),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '($totalRatings ${totalRatings == 1 ? 'review' : 'reviews'})',
                          style: TextStyle(color: Colors.grey[600], fontSize: 13),
                        ),
                      ],
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.rate_review, size: 16),
                  label: const Text('Rate'),
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (ctx) => RatingDialog(resourceId: resourceId),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
