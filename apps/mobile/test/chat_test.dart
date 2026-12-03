import 'dart:io';
import 'dart:async';
import 'dart:convert';

import 'package:anima_app/chat_inbox_page.dart';
import 'package:anima_app/chat_thread_page.dart';
import 'package:anima_app/core/api_client.dart';
import 'package:anima_app/core/chat_models.dart';
import 'package:anima_app/listing_detail_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const testListingId = '00000000-0000-0000-0000-000000000001';
const testConversationId = '00000000-0000-0000-0000-000000000002';

const testConversation = ChatConversation(
  id: testConversationId,
  listingId: testListingId,
  listingTitle: 'Healthy companion dog',
  counterpartyName: 'Approved breeder',
  canSend: true,
  updatedAt: null,
);

class FakeChatApi extends ApiClient {
  final messages = <ChatMessage>[];
  String? submittedText;
  String? submittedNonce;
  int starts = 0;
  bool requireLogin = false;
  int socketAttempts = 0;
  int messageReads = 0;
  WebSocket? fakeSocket;
  int unreadCount = 0;
  int readCalls = 0;
  String? lastReadMessageId;

  @override
  Future<List<ChatConversation>> getMyConversations() async {
    if (requireLogin) {
      throw const ApiFailure('Sign in to message animal sellers');
    }
    return [ChatConversation(
      id: testConversation.id,
      listingId: testConversation.listingId,
      listingTitle: testConversation.listingTitle,
      counterpartyName: testConversation.counterpartyName,
      canSend: testConversation.canSend,
      updatedAt: testConversation.updatedAt,
      unreadCount: unreadCount,
    )];
  }

  @override
  Future<ChatConversation> startChatForListing(String listingId) async {
    starts++;
    expect(listingId, testListingId);
    return testConversation;
  }

  @override
  Future<ChatMessagePage> getConversationMessages(
    String conversationId, {int page = 1}
  ) async {
    expect(conversationId, testConversationId);
    messageReads++;
    return ChatMessagePage(
      messages: messages.reversed.toList(),
      hasMore: false,
    );
  }

  @override
  Future<ChatMessage> sendChatMessage(
    String conversationId, String body,
    {required String clientNonce}
  ) async {
    expect(conversationId, testConversationId);
    submittedText = body;
    submittedNonce = clientNonce;
    final created = ChatMessage(
      id: '00000000-0000-0000-0000-000000000003',
      senderId: testListingId,
      senderName: 'Buyer',
      body: body,
      createdAt: null,
      clientNonce: clientNonce,
    );
    messages.add(created);
    return created;
  }

  @override
  Future<void> markConversationRead(
      String conversationId, String messageId) async {
    expect(conversationId, testConversationId);
    readCalls++;
    lastReadMessageId = messageId;
    unreadCount = 0;
  }

  @override
  Future<WebSocket?> connectConversationUpdates(String conversationId) async {
    expect(conversationId, testConversationId);
    socketAttempts++;
    return fakeSocket;
  }

  @override
  Future<AnimalListing> getListing(String id) async {
    return const AnimalListing(
      id: testListingId,
      title: 'Healthy companion dog',
      description: 'An independently moderated animal listing.',
      speciesName: 'Dogs',
      animalName: 'Bella',
      sellerName: 'Approved breeder',
      region: 'Lagos',
      currency: 'NGN',
      priceMinor: 250050,
      photoUrls: [],
    );
  }
}

class FakeRealtimeSocket extends Stream<dynamic> implements WebSocket {
  final _events = StreamController<dynamic>.broadcast();

  void emitNotice(String conversationId, String messageId) {
    _events.add(jsonEncode({
      'type': 'message.created',
      'conversation_id': conversationId,
      'message_id': messageId,
    }));
  }

  @override
  StreamSubscription<dynamic> listen(
      void Function(dynamic event)? onData,
      {Function? onError, void Function()? onDone, bool? cancelOnError}) {
    return _events.stream.listen(onData,
      onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  }

  @override
  Future<dynamic> close([int? code, String? reason]) => _events.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('chat model keeps only supported public display fields', () {
    final parsed = ChatConversation.fromJson({
      'id': testConversationId,
      'listing': testListingId,
      'listing_title': 'Healthy companion dog',
      'counterparty_name': 'Approved breeder',
      'can_send': false,
      'updated_at': '2026-11-14T12:00:00Z',
    });
    expect(parsed.canSend, isFalse);
    expect(parsed.updatedAt!.isUtc, isTrue);
  });

  test('message nonce is securely randomized and well-formed', () {
    final first = ApiClient.newChatNonce();
    final second = ApiClient.newChatNonce();
    expect(first, matches(RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    )));
    expect(first, isNot(second));
  });

  testWidgets('inbox navigates to a private conversation and sends a message',
      (tester) async {
    final api = FakeChatApi();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChatInboxPage(api: api, openAccount: () {}),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Approved breeder'), findsOneWidget);
    expect(find.text('Healthy companion dog'), findsOneWidget);
    await tester.tap(find.text('Approved breeder'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Off-platform payments'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField), 'Is the animal available for a visit?',
    );
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(api.submittedText, 'Is the animal available for a visit?');
    expect(api.submittedNonce, isNotNull);
    expect(find.text('Is the animal available for a visit?'), findsOneWidget);
    api.dispose();
  });

  testWidgets('inbox unread badge clears only after viewing a message',
      (tester) async {
    final api = FakeChatApi()..unreadCount = 3;
    api.messages.add(const ChatMessage(
      id: '00000000-0000-0000-0000-000000000099',
      senderId: testListingId,
      senderName: 'Approved breeder',
      body: 'Please confirm the animal and planned safe visit.',
      createdAt: null,
      clientNonce: '00000000-0000-0000-0000-000000000088',
    ));
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: ChatInboxPage(api: api, openAccount: () {}),
    )));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
    expect(api.readCalls, 0);
    await tester.tap(find.text('Approved breeder'));
    await tester.pumpAndSettle();
    expect(api.lastReadMessageId, api.messages.first.id);
    expect(api.readCalls, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('3'), findsNothing);
    api.dispose();
  });

  testWidgets('authenticated socket hint refreshes REST messages; unrelated hints ignored',
      (tester) async {
    final socket = FakeRealtimeSocket();
    final api = FakeChatApi()..fakeSocket = socket;
    await tester.pumpWidget(MaterialApp(
      home: ChatThreadPage(api: api, conversation: testConversation),
    ));
    await tester.pumpAndSettle();
    expect(api.socketAttempts, 1);
    expect(api.messageReads, 1);
    final id = '00000000-0000-0000-0000-000000000071';
    api.messages.add(ChatMessage(
      id: id, senderId: testListingId, senderName: 'Approved breeder',
      body: 'Safe animal handover planning is available in chat.',
      createdAt: null, clientNonce: ApiClient.newChatNonce(),
    ));
    socket.emitNotice('00000000-0000-0000-0000-000000000099', id);
    await tester.pump(const Duration(milliseconds: 500));
    expect(api.messageReads, 1);
    socket.emitNotice(testConversationId, id);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(api.messageReads, 2);
    expect(find.text('Safe animal handover planning is available in chat.'),
        findsOneWidget);
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    api.dispose();
  });

  testWidgets('inbox can filter unread conversations and search participants', (tester) async {
    final api = FakeChatApi();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ChatInboxPage(api: api, openAccount: () {}))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('chat-unread-filter')));
    await tester.pumpAndSettle();
    expect(find.text('No matching conversations.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('chat-unread-filter')));
    await tester.enterText(find.byKey(const Key('chat-search')), 'healthy');
    await tester.pumpAndSettle();
    expect(find.text('Approved breeder'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('chat-search')), 'unrelated');
    await tester.pumpAndSettle();
    expect(find.text('No matching conversations.'), findsOneWidget);
    api.dispose();
  });

  testWidgets('inbox asks a signed-out buyer to sign in', (tester) async {
    final api = FakeChatApi()..requireLogin = true;
    var opened = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChatInboxPage(
          api: api,
          openAccount: () => opened = true,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to see your private conversations.'),
        findsOneWidget);
    await tester.tap(find.text('Go to profile'));
    expect(opened, isTrue);
    api.dispose();
  });

  testWidgets('an approved animal detail opens its seller conversation',
      (tester) async {
    final api = FakeChatApi();
    await tester.pumpWidget(
      MaterialApp(home: ListingDetailPage(api: api, listingId: testListingId)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Message seller'), findsOneWidget);
    await tester.ensureVisible(find.text('Message seller'));
    await tester.tap(find.text('Message seller'));
    await tester.pumpAndSettle();
    expect(api.starts, 1);
    expect(find.text('Approved breeder'), findsOneWidget);
    api.dispose();
  });
}
