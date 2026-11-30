import 'dart:async';

import 'package:flutter/material.dart';

import 'core/api_client.dart';
import 'core/creator_models.dart';
import 'core/video_feed_models.dart';
import 'video_feed_page.dart';

/// Public creator pages expose only approved clips and an aggregate audience.
class CreatorProfilePage extends StatefulWidget {
  const CreatorProfilePage({
    required this.api,
    required this.creatorId,
    required this.openListing,
    required this.openCreator,
    super.key,
  });

  final ApiClient api;
  final String creatorId;
  final Future<void> Function(String) openListing;
  final Future<void> Function(String) openCreator;

  @override
  State<CreatorProfilePage> createState() => _CreatorProfilePageState();
}

class _CreatorProfilePageState extends State<CreatorProfilePage> {
  late Future<CreatorPublicProfile> _profileFuture;
  late Future<AnimalVideoPage> _videosFuture;
  CreatorPublicProfile? _updatedProfile;
  bool _followBusy = false;

  @override
  void initState() {
    super.initState();
    _profileFuture = widget.api.getCreatorProfile(widget.creatorId);
    _videosFuture = widget.api.getVideoFeed(creatorId: widget.creatorId);
  }

  void _reload() {
    setState(() {
      _updatedProfile = null;
      _profileFuture = widget.api.getCreatorProfile(widget.creatorId);
      _videosFuture = widget.api.getVideoFeed(creatorId: widget.creatorId);
    });
  }

  Future<void> _toggleFollow(CreatorPublicProfile profile) async {
    if (_followBusy || profile.isDemo || profile.isSelf) return;
    setState(() => _followBusy = true);
    try {
      final next = await widget.api.setCreatorFollowing(
        profile.id, !profile.isFollowing,
      );
      if (mounted) setState(() => _updatedProfile = next);
    } on ApiFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update following. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  Future<void> _watch(AnimalVideoPost first) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            title: const Text('Creator videos'),
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          body: VideoFeedPage(
            api: widget.api,
            creatorId: widget.creatorId,
            initialVideoId: first.id,
            openMarket: () => Navigator.of(context).pop(),
            openListing: widget.openListing,
            openCreator: widget.openCreator,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Animal creator')),
      body: FutureBuilder<CreatorPublicProfile>(
        future: _profileFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || snapshot.data == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('This creator is unavailable.'),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _reload, child: const Text('Retry')),
                ],
              ),
            );
          }
          final profile = _updatedProfile ?? snapshot.data!;
          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              try {
                await _profileFuture;
                await _videosFuture;
              } catch (_) {
                // FutureBuilder renders a safe unavailable state.
              }
            },
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      child: Text(
                        profile.displayName.isEmpty
                            ? 'A' : profile.displayName[0].toUpperCase(),
                        style: const TextStyle(fontSize: 26),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(profile.displayName,
                            style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 6),
                          Text(
                            '${profile.videosCount} videos  ·  '
                            '${profile.followersCount} followers',
                          ),
                          if (profile.isDemo)
                            const Text('SAMPLE CREATOR · NO REAL ACCOUNT',
                              style: TextStyle(fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (profile.isDemo)
                  const OutlinedButton(
                    onPressed: null,
                    child: Text('Demo only — following unavailable'),
                  )
                else if (profile.isSelf)
                  const OutlinedButton(
                    onPressed: null,
                    child: Text('Your creator profile'),
                  )
                else
                  FilledButton.icon(
                    key: const Key('follow-creator'),
                    onPressed: _followBusy
                        ? null : () => unawaited(_toggleFollow(profile)),
                    icon: Icon(profile.isFollowing
                        ? Icons.check : Icons.person_add_alt_1),
                    label: Text(_followBusy ? 'Updating…'
                        : profile.isFollowing ? 'Following' : 'Follow'),
                  ),
                const SizedBox(height: 24),
                Text('Videos', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                FutureBuilder<AnimalVideoPage>(
                  future: _videosFuture,
                  builder: (context, videosSnapshot) {
                    if (videosSnapshot.connectionState != ConnectionState.done) {
                      return const Center(child: Padding(
                        padding: EdgeInsets.all(30),
                        child: CircularProgressIndicator(),
                      ));
                    }
                    if (videosSnapshot.hasError || videosSnapshot.data == null) {
                      return const Text('Could not load approved videos.');
                    }
                    final posts = videosSnapshot.data!.posts;
                    if (posts.isEmpty) {
                      return const Text('No public videos are available.');
                    }
                    return Column(
                      children: [
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: posts.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 6,
                            crossAxisSpacing: 6,
                            childAspectRatio: 0.76,
                          ),
                          itemBuilder: (context, index) {
                            final clip = posts[index];
                            return InkWell(
                              key: Key('creator-video-${clip.id}'),
                              onTap: () => unawaited(_watch(clip)),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (clip.posterUrl.startsWith('https://'))
                                    Image.network(
                                      clip.posterUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stack) =>
                                          const ColoredBox(
                                            color: Colors.black12,
                                            child: Icon(Icons.pets),
                                          ),
                                    )
                                  else
                                    const ColoredBox(
                                      color: Colors.black12,
                                      child: Icon(Icons.pets),
                                    ),
                                  const Align(
                                    alignment: Alignment.center,
                                    child: Icon(Icons.play_circle,
                                      size: 34, color: Colors.white),
                                  ),
                                  Align(
                                    alignment: Alignment.bottomLeft,
                                    child: Container(
                                      padding: const EdgeInsets.all(5),
                                      color: Colors.black54,
                                      child: Text(
                                        clip.caption,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11, color: Colors.white),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        if (videosSnapshot.data!.hasMore)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: OutlinedButton(
                              onPressed: () => unawaited(_watch(posts.first)),
                              child: const Text('See all creator videos'),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
