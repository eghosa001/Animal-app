import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'core/api_client.dart';
import 'core/faunex_brand.dart';
import 'core/video_feed_models.dart';
import 'safety_actions.dart';
import 'video_comments_sheet.dart';

/// Full-height vertical feed. The server supplies only reviewed/processed clips.
class VideoFeedPage extends StatefulWidget {
  const VideoFeedPage({
    required this.api,
    required this.openMarket,
    required this.openListing,
    required this.openCreator,
    this.creatorId,
    this.initialVideoId,
    this.openThemes,
    this.openActivity,
    super.key,
  });
  final ApiClient api;
  final VoidCallback openMarket;
  final Future<void> Function(String) openListing;
  final Future<void> Function(String) openCreator;
  final String? creatorId;
  final String? initialVideoId;
  final VoidCallback? openThemes;
  final Future<void> Function()? openActivity;

  @override
  State<VideoFeedPage> createState() => _VideoFeedPageState();
}

class _VideoFeedPageState extends State<VideoFeedPage> {
  final List<AnimalVideoPost> _posts = [];
  final PageController _pageController = PageController();
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _page = 1;
  int _active = 0;
  String? _error;
  bool _followingOnly = false;
  bool _savedOnly = false;
  String _search = '';
  bool _overlayOpen = false;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPage(reset: true));
  }

  Future<void> _loadPage({required bool reset}) async {
    if (!reset && (_loadingMore || !_hasMore)) {
      return;
    }
    if (reset) {
      _loadGeneration++;
      setState(() {
        _loading = true;
        _error = null;
        _active = 0;
        _posts.clear();
        _page = 1;
        _hasMore = true;
      });
    } else {
      setState(() => _loadingMore = true);
    }
    final requestedPage = reset ? 1 : _page;
    final requestGeneration = _loadGeneration;
    try {
      final result = await widget.api.getVideoFeed(
        page: requestedPage,
        creatorId: widget.creatorId,
        followingOnly: _followingOnly,
        search: _search,
        savedOnly: _savedOnly,
      );
      if (!mounted || requestGeneration != _loadGeneration) {
        return;
      }
      setState(() {
        if (reset) _posts.clear();
        _posts.addAll(result.posts);
        if (reset) {
          final start = widget.initialVideoId == null
              ? 0
              : _posts.indexWhere((video) => video.id == widget.initialVideoId);
          _active = start < 0 ? 0 : start;
          final targetPage = _active;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _pageController.hasClients) {
              _pageController.jumpToPage(targetPage);
            }
          });
        }
        _hasMore = result.hasMore;
        _page = requestedPage + 1;
        _error = null;
      });
    } on ApiFailure catch (error) {
      if (!mounted || requestGeneration != _loadGeneration) {
        return;
      }
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted || requestGeneration != _loadGeneration) {
        return;
      }
      setState(() => _error = 'Could not load animal videos. Check your connection.');
    } finally {
      if (mounted && requestGeneration == _loadGeneration) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _selectFeed(bool following) {
    if ((following == _followingOnly && !_savedOnly) || widget.creatorId != null) {
      return;
    }
    setState(() {
      _followingOnly = following;
      _savedOnly = false;
      _posts.clear();
      _hasMore = true;
      _page = 1;
    });
    unawaited(_loadPage(reset: true));
  }

  Future<void> _openActivity() async {
    setState(() => _overlayOpen = true);
    try {
      await widget.openActivity?.call();
    } finally {
      if (mounted) {
        setState(() => _overlayOpen = false);
      }
    }
  }

  Future<void> _openSearch() async {
    var draft = _search;
    setState(() => _overlayOpen = true);
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discover animal videos'),
        content: TextFormField(
          initialValue: _search,
          autofocus: true,
          maxLength: 100,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(labelText: 'Animal, topic or creator'),
          onChanged: (value) => draft = value,
          onFieldSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, ''), child: const Text('Clear')),
          FilledButton(onPressed: () => Navigator.pop(context, draft.trim()), child: const Text('Search')),
        ],
      ),
    );
    if (!mounted) {
      return;
    }
    setState(() => _overlayOpen = false);
    if (selected == null || selected == _search) {
      return;
    }
    setState(() => _search = selected);
    await _loadPage(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (_loading && _posts.isEmpty) {
      child = const Center(child: CircularProgressIndicator(color: Colors.white));
    } else if (_posts.isEmpty) {
      child = Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.pets_rounded, size: 58, color: Colors.white),
              const SizedBox(height: 16),
              Text(
                _error ?? (_search.isNotEmpty ? 'No matching animal videos' : _savedOnly ? 'No saved videos yet' : _followingOnly
                  ? 'No videos from followed creators yet'
                  : 'No approved animal videos yet'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 18),
              ),
              const SizedBox(height: 12),
              const Text(
                'Videos will appear here after processing and safety review.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 20),
              if (_error != null)
                OutlinedButton(
                  onPressed: () => _loadPage(reset: true),
                  child: const Text('Retry'),
                ),
              TextButton(
                onPressed: widget.openMarket,
                child: const Text('Browse animal listings'),
              ),
            ],
          ),
        ),
      );
    } else {
      child = PageView.builder(
        controller: _pageController,
        scrollDirection: Axis.vertical,
        itemCount: _posts.length + (_loadingMore ? 1 : 0),
        onPageChanged: (index) {
          if (index >= _posts.length) {
            return;
          }
          setState(() => _active = index);
          if (index >= _posts.length - 3 && _hasMore) {
            unawaited(_loadPage(reset: false));
          }
        },
        itemBuilder: (context, index) {
          if (index >= _posts.length) {
            return const Center(child: CircularProgressIndicator(color: Colors.white));
          }
          final post = _posts[index];
          return _AnimalVideoTile(
            key: ValueKey(post.id),
            post: post,
            api: widget.api,
            active: index == _active && !_overlayOpen,
            onBlocked: () {
              setState(() => _posts.clear());
              unawaited(_loadPage(reset: true));
            },
            onSavedChanged: (saved) {
              final i = _posts.indexWhere((item) => item.id == post.id);
              if (i >= 0 && mounted) {
                setState(() => _posts[i] = _posts[i].copyWith(isSaved: saved));
              }
            },
            onReactionChanged: (count, liked) {
              final i = _posts.indexWhere((item) => item.id == post.id);
              if (i >= 0 && mounted) {
                setState(() {
                  _posts[i] = _posts[i].copyWith(
                    likesCount: count, isLiked: liked,
                  );
                });
              }
            },
            openListing: widget.openListing,
            openCreator: widget.openCreator,
          );
        },
      );
    }

    return ColoredBox(
      color: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(child: child),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 12,
            left: 16,
            right: 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  const FaunexMark(dark: true, width: 32),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('FAUNEX', style: TextStyle(
                    color: Colors.white, fontSize: 23, fontWeight: FontWeight.bold,
                    shadows: [Shadow(blurRadius: 5, color: Colors.black)],
                  ))),
                  if (widget.creatorId == null)
                    IconButton(
                      key: const Key('video-search'),
                      tooltip: 'Search animal videos',
                      color: Colors.white,
                      onPressed: _openSearch,
                      icon: const Icon(Icons.search),
                    ),
                  if (widget.openActivity != null)
                    IconButton(tooltip: 'Activity', color: Colors.white, onPressed: _openActivity, icon: const Icon(Icons.notifications_none)),
                  if (widget.openThemes != null)
                    IconButton.filledTonal(
                      key: const Key('open-theme-picker'),
                      tooltip: 'Switch theme',
                      onPressed: widget.openThemes,
                      icon: const Icon(Icons.palette_outlined),
                    ),
                ]),
                if (!animaDemoMode && widget.creatorId == null)
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    TextButton(
                      key: const Key('for-you-feed'),
                      onPressed: () => _selectFeed(false),
                      child: Text('For You', style: TextStyle(
                        color: _followingOnly || _savedOnly ? Colors.white70 : Colors.white,
                        fontWeight: _followingOnly || _savedOnly ? FontWeight.normal : FontWeight.bold,
                      )),
                    ),
                    TextButton(
                      key: const Key('following-feed'),
                      onPressed: () => _selectFeed(true),
                      child: Text('Following', style: TextStyle(
                        color: _followingOnly ? Colors.white : Colors.white70,
                        fontWeight: _followingOnly ? FontWeight.bold : FontWeight.normal,
                      )),
                    ),
                    TextButton(
                      key: const Key('saved-feed'),
                      onPressed: () {
                        if (_savedOnly) {
                          return;
                        }
                        setState(() { _savedOnly = true; _followingOnly = false; });
                        unawaited(_loadPage(reset: true));
                      },
                      child: Text('Saved', style: TextStyle(color: _savedOnly ? Colors.white : Colors.white70, fontWeight: _savedOnly ? FontWeight.bold : FontWeight.normal)),
                    ),
                  ])
                else
                  Text(animaDemoMode ? 'Demo preview' : 'Creator videos',
                    style: const TextStyle(color: Colors.white, fontSize: 16)),
                if (_search.isNotEmpty)
                  ActionChip(
                    avatar: const Icon(Icons.close, size: 16),
                    label: Text(_search, maxLines: 1, overflow: TextOverflow.ellipsis),
                    onPressed: () {
                      setState(() => _search = '');
                      unawaited(_loadPage(reset: true));
                    },
                  ),
              ],
            ),
          ),
          if (_posts.isNotEmpty && _error != null)
            Positioned(
              top: MediaQuery.paddingOf(context).top + (_search.isEmpty ? 115 : 165),
              left: 16, right: 16,
              child: Material(
                color: Colors.black87,
                child: ListTile(
                  title: Text(_error!, style: const TextStyle(color: Colors.white)),
                  trailing: TextButton(
                    onPressed: () => _loadPage(reset: false),
                    child: const Text('Retry'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AnimalVideoTile extends StatefulWidget {
  const _AnimalVideoTile({
    required this.post,
    required this.api,
    required this.onBlocked,
    required this.onReactionChanged,
    required this.onSavedChanged,
    required this.active,
    required this.openListing,
    required this.openCreator,
    super.key,
  });
  final AnimalVideoPost post;
  final ApiClient api;
  final VoidCallback onBlocked;
  final void Function(int count, bool liked) onReactionChanged;
  final ValueChanged<bool> onSavedChanged;
  final bool active;
  final Future<void> Function(String) openListing;
  final Future<void> Function(String) openCreator;

  @override
  State<_AnimalVideoTile> createState() => _AnimalVideoTileState();
}

class _AnimalVideoTileState extends State<_AnimalVideoTile>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  bool _muted = false;
  bool _userPaused = false;
  bool _foreground = true;
  bool _ready = false;
  bool _failed = false;
  bool _liking = false;
  bool _saving = false;
  late int _likesCount;
  late bool _liked;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _likesCount = widget.post.likesCount;
    _liked = widget.post.isLiked;
    if (widget.active) unawaited(_start());
  }

  Future<void> _start() async {
    if (_controller != null || !widget.active) {
      return;
    }
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.post.playbackUrl),
    );
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted || _controller != controller || !widget.active) {
        return;
      }
      await controller.setLooping(true);
      await controller.setVolume(_muted ? 0 : 1);
      if (_foreground && !_userPaused && widget.active && mounted && _controller == controller) {
        await controller.play();
      }
      if (mounted && _controller == controller) setState(() => _ready = true);
    } catch (_) {
      if (mounted && _controller == controller) setState(() => _failed = true);
    }
  }

  void _release() {
    final controller = _controller;
    _controller = null;
    _ready = false;
    _failed = false;
    if (controller != null) unawaited(controller.dispose());
  }

  @override
  void didUpdateWidget(covariant _AnimalVideoTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_liking) {
      _likesCount = widget.post.likesCount;
      _liked = widget.post.isLiked;
    }
    if (oldWidget.post.id != widget.post.id || !widget.active) {
      _release();
    }
    if (widget.active && _controller == null) unawaited(_start());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    final controller = _controller;
    if (controller == null || !_ready) {
      return;
    }
    if (_foreground && widget.active && !_userPaused) {
      unawaited(controller.play());
    } else {
      unawaited(controller.pause());
    }
  }

  void _togglePlayback() {
    final controller = _controller;
    if (controller == null || !_ready) {
      return;
    }
    if (controller.value.isPlaying) {
      _userPaused = true;
      unawaited(controller.pause());
    } else {
      _userPaused = false;
      if (_foreground) unawaited(controller.play());
    }
    setState(() {});
  }

  void _toggleSound() {
    _muted = !_muted;
    unawaited(_controller?.setVolume(_muted ? 0 : 1) ?? Future<void>.value());
    setState(() {});
  }

  Future<void> _openLinkedListing(String id) async {
    final controller = _controller;
    if (controller != null && _ready) {
      await controller.pause();
      if (mounted) setState(() {});
    }
    try {
      await widget.openListing(id);
    } finally {
      if (mounted && widget.active && controller == _controller && _ready) {
        if (_foreground && !_userPaused) await controller?.play();
        if (mounted) setState(() {});
      }
    }
  }

  Future<void> _openCreator(String creatorId) async {
    final controller = _controller;
    if (controller != null && _ready) await controller.pause();
    try {
      await widget.openCreator(creatorId);
    } finally {
      if (mounted && widget.active && _ready && controller == _controller) {
        if (_foreground && !_userPaused) await controller?.play();
      }
    }
  }

  Future<void> _toggleLike() async {
    if (_liking) { return; }
    final requested = !_liked;
    setState(() { _liking = true; });
    try {
      final result = await widget.api.setVideoLiked(widget.post.id, requested);
      if (!mounted) { return; }
      setState(() {
        _likesCount = result.likesCount;
        _liked = result.isLiked;
      });
      widget.onReactionChanged(result.likesCount, result.isLiked);
    } on ApiFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update video like. Try again.')),
        );
      }
    } finally {
      if (mounted) { setState(() { _liking = false; }); }
    }
  }

  Future<void> _toggleSaved() async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await widget.api.setVideoSaved(widget.post.id, !widget.post.isSaved);
      if (mounted) {
        widget.onSavedChanged(saved);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error is ApiFailure ? error.message : 'Could not update saved video.')));
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _openComments() async {
    final controller = _controller;
    if (controller != null && _ready) {
      await controller.pause();
    }
    if (!mounted) {
      return;
    }
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: false,
        builder: (context) => VideoCommentsSheet(
          api: widget.api,
          videoId: widget.post.id,
        ),
      );
    } finally {
      if (mounted && widget.active && _ready && controller == _controller) {
        if (_foreground && !_userPaused) await controller?.play();
      }
    }
  }

  Future<void> _reportClip() async {
    final controller = _controller;
    if (controller != null && _ready) {
      await controller.pause();
    }
    if (!mounted) {
      return;
    }
    await openSafetyReport(
      context: context,
      api: widget.api,
      targetType: 'video',
      targetId: widget.post.id,
    );
    if (mounted && widget.active && _ready && controller == _controller) {
      if (_foreground && !_userPaused) await controller?.play();
    }
  }

  Future<void> _blockCreator() async {
    final blocked = await confirmBlockAccount(
      context: context,
      api: widget.api,
      userId: widget.post.creatorId,
    );
    if (blocked && mounted) {
      widget.onBlocked();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final size = controller?.value.size ?? Size.zero;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _togglePlayback,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // A verified poster avoids a black first frame on slow mobile networks.
          if (!_ready && widget.post.posterUrl.startsWith('https://'))
            Image.network(
              widget.post.posterUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  const ColoredBox(color: Colors.black),
            ),
          if (_ready && controller != null && size.width > 0 && size.height > 0)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: size.width,
                height: size.height,
                child: VideoPlayer(controller),
              ),
            ),
          if (!_ready)
            Center(
              child: _failed
                  ? FilledButton.icon(
                      onPressed: () {
                        _release();
                        unawaited(_start());
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry video'),
                    )
                  : const CircularProgressIndicator(color: Colors.white),
            ),
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black26, Colors.transparent, Colors.black87],
                    stops: [0, 0.5, 1],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 14, bottom: 96,
            child: Column(
              children: [
                IconButton(
                  tooltip: _muted ? 'Unmute video' : 'Mute video',
                  onPressed: _toggleSound,
                  color: Colors.white,
                  iconSize: 30,
                  icon: Icon(_muted ? Icons.volume_off : Icons.volume_up),
                ),
                const SizedBox(height: 12),
                if (!widget.post.isDemo) IconButton(
                  key: const Key('video-like'),
                  tooltip: _liked ? 'Unlike video' : 'Like video',
                  onPressed: _liking ? null : () => unawaited(_toggleLike()),
                  color: _liked ? Colors.redAccent : Colors.white,
                  iconSize: 34,
                  icon: Icon(_liked ? Icons.favorite : Icons.favorite_border),
                ),
                if (!widget.post.isDemo) Text(
                  _likesCount > 9999 ? '${(_likesCount / 1000).toStringAsFixed(1)}k'
                      : '$_likesCount',
                  style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                if (!widget.post.isDemo) IconButton(
                  tooltip: 'Comments',
                  onPressed: () => unawaited(_openComments()),
                  color: Colors.white,
                  iconSize: 30,
                  icon: const Icon(Icons.mode_comment_outlined),
                ),
                if (!widget.post.isDemo) Text(
                  widget.post.commentsCount > 9999
                      ? '${(widget.post.commentsCount / 1000).toStringAsFixed(1)}k'
                      : '${widget.post.commentsCount}',
                  style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                if (!widget.post.isDemo) IconButton(
                  tooltip: widget.post.isSaved ? 'Remove saved video' : 'Save video',
                  onPressed: _saving ? null : () => unawaited(_toggleSaved()),
                  color: Colors.white,
                  icon: Icon(widget.post.isSaved ? Icons.bookmark : Icons.bookmark_border),
                ),
                if (!widget.post.isDemo) IconButton(
                  tooltip: 'Report video',
                  onPressed: () => unawaited(_reportClip()),
                  color: Colors.white,
                  iconSize: 28,
                  icon: const Icon(Icons.flag_outlined),
                ),
                if (!widget.post.isDemo && widget.post.creatorId.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  IconButton(
                    tooltip: 'Block creator',
                    onPressed: () => unawaited(_blockCreator()),
                    color: Colors.white,
                    iconSize: 28,
                    icon: const Icon(Icons.block),
                  ),
                ],
                const SizedBox(height: 16),
                IconButton(
                  tooltip: controller?.value.isPlaying == true ? 'Pause video' : 'Play video',
                  onPressed: _togglePlayback,
                  color: Colors.white,
                  iconSize: 30,
                  icon: Icon(controller?.value.isPlaying == true ? Icons.pause : Icons.play_arrow),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 36, left: 16, right: 90,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.post.isDemo)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text('SAMPLE VIDEO · NOT A REAL LISTING',
                      style: TextStyle(color: Colors.amberAccent, fontSize: 12,
                        fontWeight: FontWeight.bold)),
                  ),
                if (widget.post.creatorId.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      key: const Key('video-creator-profile'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: () => unawaited(_openCreator(widget.post.creatorId)),
                      child: Text('@${widget.post.creatorName}', style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.bold,
                      )),
                    ),
                  )
                else
                  Text('@${widget.post.creatorName}', style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white,
                  )),
                const SizedBox(height: 8),
                Text(widget.post.caption, maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 15)),
                if (widget.post.listing case final listing?) ...[
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => unawaited(_openLinkedListing(listing.id)),
                    icon: const Icon(Icons.pets),
                    label: Text('View animal · ${listing.displayPrice}',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
