import 'package:anima_app/activity_page.dart';
import 'package:anima_app/core/api_client.dart';
import 'package:anima_app/core/chat_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class ActivityApi extends ApiClient {
  @override
  Future<List<ChatConversation>> getMyConversations() async => [
    const ChatConversation(id: '1', listingId: '2', listingTitle: 'Animal listing', counterpartyName: 'Breeder', canSend: true, updatedAt: null, unreadCount: 2),
    const ChatConversation(id: '3', listingId: '4', listingTitle: 'Read listing', counterpartyName: 'Read participant', canSend: true, updatedAt: null),
  ];

  @override
  Future<List<Map<String, dynamic>>> getMyVideos() async => [{'caption': 'Animal enrichment', 'state': 'approved'}];
}

void main() {
  testWidgets('activity shows private unread conversations and video review status', (tester) async {
    final api = ActivityApi();
    await tester.pumpWidget(MaterialApp(home: ActivityPage(api: api)));
    await tester.pumpAndSettle();
    expect(find.text('Breeder'), findsOneWidget);
    expect(find.text('Read participant'), findsNothing);
    expect(find.text('Animal enrichment'), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);
    api.dispose();
  });
}
