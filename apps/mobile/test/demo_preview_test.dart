import 'package:anima_app/core/api_client.dart';
import 'package:anima_app/demo/demo_catalog.dart';
import 'package:anima_app/demo/demo_account_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

void main() {
  testWidgets('demo account switches between local buyer and breeder',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: DemoAccountPreviewPage()),
    ));
    expect(find.text('FAUNEX Demo Buyer'), findsOneWidget);
    expect(find.text('FAUNEX Demo Breeder'), findsNothing);
    await tester.tap(find.text('Breeder'));
    await tester.pumpAndSettle();
    expect(find.text('FAUNEX Demo Breeder'), findsOneWidget);
    expect(find.text('Not completed — demonstration only'), findsOneWidget);
    expect(find.text('4 sample clips, 2 fictional animal cards'), findsOneWidget);
  });

  test('explicit demo build uses licensed sample videos without API traffic',
      () async {
    expect(animaDemoMode, true);
    var calls = 0;
    final api = ApiClient(
      baseUrl: 'https://api.example.invalid',
      client: MockClient((request) async {
        calls++;
        throw StateError('Demo video catalog must be usable offline');
      }),
    );
    final page = await api.getVideoFeed();
    expect(page.posts.length, 4);
    expect(page.hasMore, false);
    expect(page.posts.every((video) => video.isDemo), true);
    expect(page.posts.every((video) => video.listing!.isDemo), true);
    expect(page.posts.every((video) =>
      video.playbackUrl.startsWith('https://assets.mixkit.co/videos/')), true);
    expect((await api.getVideoFeed(page: 2)).posts, isEmpty);
    expect(calls, 0);
    api.dispose();
  }, skip: !animaDemoMode);

  test('release client preview blocks real API requests', () async {
    var calls = 0;
    final api = ApiClient(
      client: MockClient((request) async {
        calls++;
        throw StateError('Preview must not call the API');
      }),
    );
    await expectLater(api.login('test@example.invalid', 'not-a-real-password'),
      throwsA(isA<ApiFailure>()));
    expect(calls, 0);
    api.dispose();
  }, skip: !animaClientPreview);

  test('demo sample animals and profiles cannot turn into real listing links',
      () async {
    final api = ApiClient(
      client: MockClient((request) async =>
        throw StateError('No API access in demo mode')),
    );
    final all = await api.getListings();
    expect(all.length, 2);
    expect(all.every((item) => item.isDemo), true);
    expect(all.first.title, contains('DEMO'));
    expect(all.first.displayPrice, '₦300000.00');
    final item = await api.getListing(demoDogListingId);
    expect(item.isDemo, true);
    expect(item.sellerName, 'FAUNEX Demo Breeder');
    expect(item.photoUrls.single,
      'https://assets.mixkit.co/videos/1491/1491-thumb-720-0.jpg');
    expect(
      () => api.getListing('22222222-2222-4222-8222-222222222299'),
      throwsA(isA<ApiFailure>()),
    );
    api.dispose();
  }, skip: !animaDemoMode);
}
