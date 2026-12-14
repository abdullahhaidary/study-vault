import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../../core/database/built_in_data.dart';
import '../../../core/storage/reading_positions.dart';
import '../../favorites/presentation/favorite_star_button.dart';
import 'video_lesson_companion.dart';

class VideoStudyScreen extends ConsumerStatefulWidget {
  const VideoStudyScreen({
    super.key,
    required this.resourceId,
    required this.title,
    required this.filePath,
    this.lessonId,
  });

  final String resourceId;
  final String title;
  final String filePath;

  /// When set, the player can open this lesson's PDFs and study materials
  /// on top of the video without disposing playback.
  final String? lessonId;

  @override
  ConsumerState<VideoStudyScreen> createState() => _VideoStudyScreenState();
}

class _VideoStudyScreenState extends ConsumerState<VideoStudyScreen> {
  late final ReadingPositions _positions;
  late final String _key;
  VideoPlayerController? _player;
  String? _error;
  Timer? _hideTimer;
  bool _controls = true;
  bool _ready = false;
  bool _playing = false;
  double? _drag;
  int _savedSecond = -1;

  bool get _external =>
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.windows;

  @override
  void initState() {
    super.initState();
    _positions = ref.read(readingPositionsProvider);
    _key = readingPositionKey(widget.filePath, widget.resourceId, 'video');
    _open();
  }

  Future<void> _open() async {
    final file = File(widget.filePath);
    if (!await file.exists()) {
      if (mounted) {
        setState(
          () => _error = 'This video is missing. Add it to the lesson again.',
        );
      }
      return;
    }
    if (!mounted) return;
    try {
      if (_external) {
        final opened = await launchUrl(
          file.uri,
          mode: LaunchMode.externalApplication,
        );
        if (!opened && mounted) {
          setState(
            () => _error = 'Choose a default video player on this computer.',
          );
        }
        return;
      }
      final player = VideoPlayerController.file(file);
      _player = player;
      await Future.wait([player.initialize(), _positions.load()]);
      if (!mounted) return;
      final saved = _positions.get(_key);
      final ms = (saved['milliseconds'] ?? 0).round();
      if (ms > 0 && ms < player.value.duration.inMilliseconds) {
        await player.seekTo(Duration(milliseconds: ms));
      }
      if (!mounted) return;
      final speed = saved['speed'];
      if (speed != null && _rates.contains(speed)) {
        await player.setPlaybackSpeed(speed);
      }
      if (!mounted) return;
      player.addListener(_changed);
      setState(() => _ready = true);
      await player.play();
    } catch (_) {
      if (mounted) setState(() => _error = _playbackError);
    }
  }

  static const _rates = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
  static const _playbackError =
      'Could not play this video. Try an MP4 with H.264 video and AAC audio.';

  void _remember(VideoPlayerValue value) {
    if (!value.isInitialized || value.hasError) return;
    _savedSecond = value.position.inSeconds;
    _positions.save(_key, {
      'milliseconds': value.isCompleted
          ? 0
          : value.position.inMilliseconds.toDouble(),
      'speed': value.playbackSpeed,
    });
  }

  void _changed() {
    final value = _player!.value;
    if (value.hasError) {
      setState(() => _error = _playbackError);
      return;
    }
    final changed = _playing != value.isPlaying;
    if (changed ||
        value.isCompleted ||
        (value.position.inSeconds - _savedSecond).abs() >= 5) {
      _remember(value);
    }
    if (changed) {
      _playing = value.isPlaying;
      _showControls();
    }
  }

  void _showControls() {
    _hideTimer?.cancel();
    if (!_controls) setState(() => _controls = true);
    if (_playing &&
        _drag == null &&
        !MediaQuery.accessibleNavigationOf(context)) {
      _hideTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _controls = false);
      });
    }
  }

  Future<void> _openLessonCompanion() async {
    final lessonId = widget.lessonId;
    if (lessonId == null) return;
    final target = await pickVideoLessonCompanion(context, lessonId: lessonId);
    if (target == null || !mounted) return;

    final player = _player;
    final resume = player != null && player.value.isPlaying;
    if (resume) await player.pause();
    if (!mounted) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => resolveVideoCompanionPage(target),
      ),
    );
    if (!mounted) return;
    if (resume && _player != null && _player!.value.isInitialized) {
      await _player!.play();
    }
  }

  List<Widget> get _actions => [
    if (widget.lessonId != null)
      IconButton(
        tooltip: 'Lesson materials',
        onPressed: _openLessonCompanion,
        icon: const Icon(Icons.menu_book_outlined),
      ),
    FavoriteStarButton(
      entityType: FavoriteEntityType.material,
      entityId: widget.resourceId,
    ),
  ];

  @override
  void dispose() {
    _hideTimer?.cancel();
    final player = _player;
    if (player != null) {
      player.removeListener(_changed);
      if (_ready) _remember(player.value);
      unawaited(player.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = _player;
    final error = _error;
    final header = AppBar(
      title: Text(widget.title),
      actions: _actions,
    );
    if (error != null || _external || !_ready || player == null) {
      return Scaffold(
        appBar: header,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: error != null
                ? Text(error, textAlign: TextAlign.center)
                : _external
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FilledButton.icon(
                        onPressed: _open,
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Open in video player'),
                      ),
                      if (widget.lessonId != null) ...[
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: _openLessonCompanion,
                          icon: const Icon(Icons.menu_book_outlined),
                          label: const Text('Lesson materials'),
                        ),
                      ],
                    ],
                  )
                : const CircularProgressIndicator(),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (_controls) {
                  _hideTimer?.cancel();
                  setState(() => _controls = false);
                } else {
                  _showControls();
                }
              },
              child: Center(
                child: AspectRatio(
                  aspectRatio: player.value.aspectRatio,
                  child: VideoPlayer(player),
                ),
              ),
            ),
            if (_controls)
              Align(
                alignment: Alignment.topCenter,
                child: SizedBox(height: kToolbarHeight, child: header),
              ),
            ValueListenableBuilder(
              valueListenable: player,
              builder: (context, value, _) => Stack(
                children: [
                  if (value.isBuffering)
                    const Center(
                      child: IgnorePointer(child: CircularProgressIndicator()),
                    ),
                  if (_controls)
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: _transport(player, value),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _transport(VideoPlayerController player, VideoPlayerValue value) {
    final duration = value.duration.inMilliseconds.toDouble();
    final position = (_drag ?? value.position.inMilliseconds.toDouble()).clamp(
      0.0,
      duration,
    );
    return Material(
      color: Colors.black87,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  _clock(position.round()),
                  style: const TextStyle(color: Colors.white),
                ),
                Expanded(
                  child: Slider(
                    value: position,
                    max: duration,
                    onChanged: (ms) {
                      _hideTimer?.cancel();
                      setState(() => _drag = ms);
                    },
                    onChangeEnd: (ms) async {
                      await player.seekTo(Duration(milliseconds: ms.round()));
                      if (!mounted) return;
                      setState(() => _drag = null);
                      _showControls();
                    },
                  ),
                ),
                Text(
                  _clock(duration.round()),
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  color: Colors.white,
                  tooltip: 'Back 10 seconds',
                  onPressed: () {
                    _showControls();
                    player.seekTo(value.position - const Duration(seconds: 10));
                  },
                  icon: const Icon(Icons.replay_10),
                ),
                IconButton.filled(
                  tooltip: value.isPlaying ? 'Pause' : 'Play',
                  onPressed: value.isPlaying ? player.pause : player.play,
                  icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
                ),
                IconButton(
                  color: Colors.white,
                  tooltip: 'Forward 10 seconds',
                  onPressed: () {
                    _showControls();
                    player.seekTo(value.position + const Duration(seconds: 10));
                  },
                  icon: const Icon(Icons.forward_10),
                ),
                PopupMenuButton<double>(
                  tooltip: 'Playback speed',
                  initialValue: value.playbackSpeed,
                  onOpened: () => _hideTimer?.cancel(),
                  onCanceled: _showControls,
                  onSelected: (rate) {
                    player.setPlaybackSpeed(rate);
                    _showControls();
                  },
                  itemBuilder: (_) => [
                    for (final rate in _rates)
                      PopupMenuItem(value: rate, child: Text('$rate×')),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      '${value.playbackSpeed}×',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
                if (widget.lessonId != null)
                  IconButton(
                    color: Colors.white,
                    tooltip: 'Lesson materials',
                    onPressed: () {
                      _showControls();
                      _openLessonCompanion();
                    },
                    icon: const Icon(Icons.menu_book_outlined),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _clock(int ms) {
    final time = Duration(milliseconds: ms);
    String digits(int value) => value.toString().padLeft(2, '0');
    final seconds = digits(time.inSeconds % 60);
    if (time.inHours == 0) return '${time.inMinutes}:$seconds';
    return '${time.inHours}:${digits(time.inMinutes % 60)}:$seconds';
  }
}
