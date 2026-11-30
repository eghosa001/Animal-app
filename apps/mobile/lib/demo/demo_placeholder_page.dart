import 'package:flutter/material.dart';

/// Simulates navigation without silently contacting real services.
class DemoPlaceholderPage extends StatelessWidget {
  const DemoPlaceholderPage({required this.kind, super.key});
  final String kind;

  @override
  Widget build(BuildContext context) {
    final creator = kind == 'create';
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(creator ? Icons.video_call_outlined
                : Icons.forum_outlined, size: 68),
            const SizedBox(height: 18),
            Text(creator ? 'Creator studio' : 'Animal conversations',
              style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 14),
            Text(creator
                ? 'The real app supports private video uploads, animal '
                    'listing drafts and staff review. Demo builds do not '
                    'upload media or impersonate verified breeders.'
                : 'The real app supports private buyer–seller chat, '
                    'offers and read receipts. Demo builds do not '
                    'send messages or create actual purchase requests.',
              textAlign: TextAlign.center),
            const SizedBox(height: 16),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'SAMPLE MODE · No real animal transactions, escrow, '
                  'identity verification or payments.',
                  textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
