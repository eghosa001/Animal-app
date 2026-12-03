import 'package:flutter/material.dart';

import 'demo_catalog.dart';

/// Purely local persona switcher. No password, JWT, seller certification or
/// account state is fabricated or written to the real API.
class DemoAccountPreviewPage extends StatefulWidget {
  const DemoAccountPreviewPage({super.key});

  @override
  State<DemoAccountPreviewPage> createState() =>
      _DemoAccountPreviewPageState();
}

class _DemoAccountPreviewPageState extends State<DemoAccountPreviewPage> {
  bool _showSeller = false;

  @override
  Widget build(BuildContext context) {
    final name = _showSeller ? 'FAUNEX Demo Breeder' : 'FAUNEX Demo Buyer';
    final email = _showSeller ? demoSellerEmail : demoBuyerEmail;
    final color = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Preview accounts', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text('Two sample personas are built into this APK. '
          'Neither is a real customer or verified business.'),
        const SizedBox(height: 16),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment<bool>(
              value: false, label: Text('Buyer'),
              icon: Icon(Icons.shopping_bag_outlined)),
            ButtonSegment<bool>(
              value: true, label: Text('Breeder'),
              icon: Icon(Icons.pets_outlined)),
          ],
          selected: {_showSeller},
          onSelectionChanged: (values) {
            setState(() => _showSeller = values.first);
          },
        ),
        const SizedBox(height: 22),
        CircleAvatar(
          radius: 39,
          backgroundColor: color.primaryContainer,
          child: Icon(_showSeller ? Icons.pets : Icons.person,
            size: 43, color: color.onPrimaryContainer),
        ),
        const SizedBox(height: 14),
        Center(child: Text(name,
          style: Theme.of(context).textTheme.titleLarge)),
        const SizedBox(height: 5),
        Center(child: Text(email)),
        const SizedBox(height: 14),
        const Center(child: Chip(
          avatar: Icon(Icons.science_outlined, size: 18),
          label: Text('DEMO · Not identity verified'),
        )),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: Text(_showSeller ? 'Sample breeder profile' :
                  'Sample customer profile'),
                subtitle: Text(_showSeller
                    ? 'Example animal content, no verified breeder licence'
                    : 'Explore example videos and sample animal listings'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: const Text('Verification'),
                subtitle: const Text('Not completed — demonstration only'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.payments_outlined),
                title: const Text('Payments and orders'),
                subtitle: const Text('Not available in preview'),
              ),
              if (_showSeller) ...[
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.photo_library_outlined),
                  title: Text('Content preview'),
                  subtitle: Text('4 sample clips, 2 fictional animal cards'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'To exercise real sign-in, email verification, private chat and '
          'seller review, use a non-demo development build connected to '
          'your own local Django API. Do not use these sample identities '
          'for real sales or customer conversations.',
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
