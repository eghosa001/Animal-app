import 'package:anima_app/core/api_client.dart';
import 'package:anima_app/core/creator_models.dart';
import 'package:anima_app/demo/demo_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:http/testing.dart';

void main() {
  test('creator profile requires explicit safe public fields', () {
    final profile = CreatorPublicProfile.fromJson({
      'id': demoSellerId,
      'display_name': 'Animal creator',
      'videos_count': 2,
      'followers_count': 11,
      'is_following': true,
      'is_self': false,
    });
    expect(profile.videosCount, 2);
    expect(profile.followersCount, 11);
    expect(profile.isFollowing, isTrue);
    expect(profile.isSelf, isFalse);
    expect(
      () => CreatorPublicProfile.fromJson({
        'id': demoSellerId,
        'display_name': 'Animal creator',
        'videos_count': -1,
        'followers_count': 0,
        'is_following': false,
        'is_self': false,
      }),
      throwsFormatException,
    );
  });

  test('creator profile and follow use exact secure API routes', () async {
    FlutterSecureStorage.setMockInitialValues({
      'anima_access': 'mock-access-token',
    });
    final seen = <String>[];
    var followCount = 0;
    final api = ApiClient(
      baseUrl: 'https://api.example.invalid',
      client: MockClient((request) async {
        seen.add('${request.method} ${request.url.path}');
        expect(request.url.host, 'api.example.invalid');
        expect(request.headers['Authorization'], 'Bearer mock-access-token');
        if (request.method == 'PUT') followCount = 1;
        if (request.method == 'DELETE') followCount = 0;
        return http.Response(jsonEncode({
          'id': demoSellerId,
          'display_name': 'Example creator',
          'videos_count': 1,
          'followers_count': followCount,
          'is_following': followCount == 1,
          'is_self': false,
        }), 200);
      }),
    );
    final profile = await api.getCreatorProfile(demoSellerId);
    expect(profile.displayName, 'Example creator');
    expect(profile.isFollowing, isFalse);
    final followed = await api.setCreatorFollowing(demoSellerId, true);
    expect(followed.isFollowing, isTrue);
    expect(followed.followersCount, 1);
    final unfollowed = await api.setCreatorFollowing(demoSellerId, false);
    expect(unfollowed.isFollowing, isFalse);
    expect(seen, [
      'GET /api/v1/feed/creators/$demoSellerId/',
      'PUT /api/v1/feed/creators/$demoSellerId/follow/',
      'DELETE /api/v1/feed/creators/$demoSellerId/follow/',
    ]);
    api.dispose();
  }, skip: animaDemoMode);

  test('filtered feed sends both creator and Following server selectors', () async {
    FlutterSecureStorage.setMockInitialValues({});
    late Uri requested;
    final api = ApiClient(
      baseUrl: 'https://api.example.invalid',
      client: MockClient((request) async {
        requested = request.url;
        return http.Response(
          '{"count":0,"next":null,"results":[]}', 200,
        );
      }),
    );
    final feed = await api.getVideoFeed(
      page: 2, creatorId: demoSellerId, followingOnly: true,
    );
    expect(feed.posts, isEmpty);
    expect(requested.path, '/api/v1/feed/videos/');
    expect(requested.queryParameters, {
      'page': '2', 'creator_id': demoSellerId, 'following': '1',
    });
    api.dispose();
  }, skip: animaDemoMode);

  test('sample creator cannot follow or fetch real user data', () async {
    expect(animaDemoMode, isTrue);
    var calls = 0;
    final api = ApiClient(
      client: MockClient((request) async {
        calls++;
        throw StateError('Demo cannot call live API');
      }),
    );
    final profile = await api.getCreatorProfile(demoSellerId);
    expect(profile.isDemo, isTrue);
    expect(profile.displayName, 'Anima Demo Breeder');
    expect(profile.videosCount, 4);
    expect(profile.followersCount, 0);
    expect(profile.isFollowing, isFalse);
    final clips = await api.getVideoFeed(creatorId: demoSellerId);
    expect(clips.posts.length, 4);
    expect((await api.getVideoFeed(followingOnly: true)).posts, isEmpty);
    await expectLater(
      api.setCreatorFollowing(demoSellerId, true),
      throwsA(isA<ApiFailure>()),
    );
    await expectLater(
      api.getCreatorProfile('44444444-4444-4444-8444-444444444444'),
      throwsA(isA<ApiFailure>()),
    );
    expect(calls, 0);
    api.dispose();
  }, skip: !animaDemoMode);
}
