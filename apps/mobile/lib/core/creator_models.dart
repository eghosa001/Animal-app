/// Public creator identity derived only from approved video content.
/// No email, identity evidence or private follower list is exposed.
class CreatorPublicProfile {
  const CreatorPublicProfile({
    required this.id,
    required this.displayName,
    required this.videosCount,
    required this.followersCount,
    required this.isFollowing,
    required this.isSelf,
    this.isDemo = false,
  });

  final String id;
  final String displayName;
  final int videosCount;
  final int followersCount;
  final bool isFollowing;
  final bool isSelf;
  final bool isDemo;

  factory CreatorPublicProfile.fromJson(Map<String, dynamic> value) {
    final id = value['id'];
    final name = value['display_name'];
    final videos = value['videos_count'];
    final followers = value['followers_count'];
    if (id is! String || id.isEmpty ||
        name is! String || name.trim().isEmpty ||
        videos is! int || videos < 0 ||
        followers is! int || followers < 0 ||
        value['is_following'] is! bool ||
        value['is_self'] is! bool) {
      throw const FormatException('Unexpected creator profile response');
    }
    return CreatorPublicProfile(
      id: id,
      displayName: name,
      videosCount: videos,
      followersCount: followers,
      isFollowing: value['is_following'] as bool,
      isSelf: value['is_self'] as bool,
      isDemo: value['is_demo'] == true,
    );
  }
}
