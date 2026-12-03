import 'package:flutter/material.dart';
import 'core/api_client.dart';
import 'core/chat_models.dart';
import 'chat_thread_page.dart';

/// A private activity overview from real inbox and creator-status endpoints.
/// It does not claim to provide push notifications or a read-receipt history.
class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key, required this.api});
  final ApiClient api;

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  late Future<List<ChatConversation>> _messages;
  late Future<List<Map<String, dynamic>>> _videos;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _messages = animaDemoMode ? Future.value([]) : widget.api.getMyConversations();
    _videos = animaDemoMode ? Future.value([]) : widget.api.getMyVideos();
  }

  Future<void> _refresh() async {
    setState(_reload);
    await Future.wait<void>([
      _messages.then<void>((_) {}, onError: (Object _) {}),
      _videos.then<void>((_) {}, onError: (Object _) {}),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Activity'), actions: [
        IconButton(tooltip: 'Refresh activity', onPressed: _refresh, icon: const Icon(Icons.refresh)),
      ]),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (animaDemoMode) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Sample preview. Real activity appears after signing in to a connected environment.'))),
            Text('Unread conversations', style: Theme.of(context).textTheme.titleLarge),
            FutureBuilder<List<ChatConversation>>(
              future: _messages,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const LinearProgressIndicator();
                }
                if (snapshot.hasError) {
                  return const ListTile(title: Text('Messages unavailable'), subtitle: Text('Sign in or refresh to try again.'));
                }
                final rows = (snapshot.data ?? []).where((item) => item.unreadCount > 0).toList();
                if (rows.isEmpty) {
                  return const ListTile(title: Text('No unread conversations'), leading: Icon(Icons.mark_email_read_outlined));
                }
                return Column(children: [
                  for (final item in rows)
                    Card(child: ListTile(
                      leading: Badge(label: Text('${item.unreadCount}'), child: const Icon(Icons.chat_bubble_outline)),
                      title: Text(item.counterpartyName),
                      subtitle: Text(item.listingTitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => ChatThreadPage(api: widget.api, conversation: item)));
                        if (mounted) await _refresh();
                      },
                    )),
                ]);
              },
            ),
            const SizedBox(height: 24),
            Text('Your video review status', style: Theme.of(context).textTheme.titleLarge),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _videos,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const LinearProgressIndicator();
                }
                if (snapshot.hasError) {
                  return const ListTile(title: Text('Video updates unavailable'), subtitle: Text('Sign in or refresh to try again.'));
                }
                final rows = snapshot.data ?? [];
                if (rows.isEmpty) {
                  return const ListTile(title: Text('No video submissions yet'), leading: Icon(Icons.movie_outlined));
                }
                return Column(children: [
                  for (final item in rows)
                    Card(child: ListTile(
                      leading: Icon(item['state'] == 'approved' ? Icons.check_circle_outline : Icons.movie_outlined),
                      title: Text(item['caption']?.toString() ?? 'Animal video', maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text(item['state'] == 'approved' ? 'Approved' : item['state']?.toString() ?? 'Unknown'),
                    )),
                ]);
              },
            ),
            const SizedBox(height: 16),
            const Text('Activity is refreshed from your account. Device push notifications are not enabled.'),
          ],
        ),
      ),
    );
  }
}
