import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault/features/favorites/data/favorites_providers.dart';
import 'package:study_vault/features/lessons/presentation/video_study_screen.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Exercise the real controller and widgets without requiring a hardware codec.
class _Player extends VideoPlayerPlatform {
  Duration position = Duration.zero;
  double speed = 1;
  bool playing = false;
  int opened = 0;
  int disposed = 0;

  @override
  Future<void> init() async {}

  @override
  Future<int> createWithOptions(VideoCreationOptions options) async {
    expect(options.dataSource.sourceType, DataSourceType.file);
    position = Duration.zero;
    speed = 1;
    return ++opened;
  }

  @override
  Future<void> dispose(int id) async {
    disposed++;
    playing = false;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int id) => Stream.value(
    VideoEvent(
      eventType: VideoEventType.initialized,
      size: const Size(640, 360),
      duration: const Duration(seconds: 35),
    ),
  );

  @override
  Future<void> play(int id) async => playing = true;

  @override
  Future<void> pause(int id) async => playing = false;

  @override
  Future<void> setVolume(int id, double volume) async {}

  @override
  Future<void> setLooping(int id, bool looping) async {}

  @override
  Future<void> setPlaybackSpeed(int id, double rate) async => speed = rate;

  @override
  Future<void> seekTo(int id, Duration target) async => position = target;

  @override
  Future<Duration> getPosition(int id) async => position;

  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      const ColoredBox(key: ValueKey('picture'), color: Colors.black);
}

void main() {
  testWidgets('the phone player restores position and speed per attachment', (
    tester,
  ) async {
    final original = VideoPlayerPlatform.instance;
    final player = _Player();
    VideoPlayerPlatform.instance = player;
    addTearDown(() => VideoPlayerPlatform.instance = original);
    SharedPreferences.setMockInitialValues({});
    final root = Directory.systemTemp.createTempSync('video-reader-');
    addTearDown(() => root.deleteSync(recursive: true));
    final file = File('${root.path}/lecture.mp4')..createSync();

    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isFavoriteProvider.overrideWith((_, _) => Stream.value(false)),
        ],
        child: MaterialApp(navigatorKey: nav, home: const Scaffold()),
      ),
    );

    Future<void> open(String id) async {
      nav.currentState!.push(
        MaterialPageRoute(
          builder: (_) => VideoStudyScreen(
            resourceId: id,
            title: 'Lecture',
            filePath: file.path,
          ),
        ),
      );
      await tester.pump();
      // The file existence check runs outside the fake Flutter clock.
      for (var i = 0; i < 30 && !player.playing; i++) {
        await tester.runAsync(() => file.exists());
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(player.playing, isTrue);
    }

    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
    }

    Future<void> close() async {
      await tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(VideoStudyScreen), findsNothing);
      // Controller disposal waits for native event subscription cleanup.
      for (var i = 0; i < 10 && player.disposed != player.opened; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }
      expect(player.disposed, player.opened);
      expect(player.playing, isFalse);
    }

    await open('one');
    await tap(find.byTooltip('Pause'));
    expect(player.playing, isFalse);
    await tap(find.byTooltip('Forward 10 seconds'));
    await tap(find.byTooltip('Forward 10 seconds'));
    expect(player.position.inSeconds, 20);
    await tap(find.byTooltip('Back 10 seconds'));
    expect(player.position.inSeconds, 10);
    await tap(find.byTooltip('Playback speed'));
    await tap(find.text('1.5×'));
    await tap(find.byTooltip('Play'));
    expect(player.speed, 1.5);
    tester.view.physicalSize = const Size(740, 330);
    await tester.pump(const Duration(seconds: 5));
    expect(find.byTooltip('Pause'), findsNothing);
    await tap(find.byKey(const ValueKey('picture')));
    expect(find.byTooltip('Pause'), findsOneWidget);
    await close();

    await open('one');
    expect(player.speed, 1.5);
    expect(player.position.inSeconds, 10);
    await close();

    await open('two');
    expect(player.speed, 1);
    expect(player.position, Duration.zero);
    await close();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
