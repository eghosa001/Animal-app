import 'package:anima_app/core/api_client.dart';
import 'package:anima_app/core/creator_models.dart';
import 'package:anima_app/demo/demo_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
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
