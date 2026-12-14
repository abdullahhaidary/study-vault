import 'dart:io';

import 'package:drift/native.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_vault/app/routes.dart';
import 'package:study_vault/core/database/app_database.dart';
import 'package:study_vault/core/navigation/study_navigator.dart';
import 'package:study_vault/core/storage/material_storage.dart';
import 'package:study_vault/core/storage/study_vault_paths.dart';
import 'package:study_vault/features/lessons/data/materials_providers.dart';
import 'package:study_vault/features/lessons/data/video_import.dart';

void main() {
  late Directory root;
  late AppDatabase db;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('study-videos-');
    StudyVaultPaths.useLibraryRoot(root);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final now = DateTime(2026);
    await db.insertClass(
      ClassesCompanion.insert(
        id: 'c',
        name: 'Class',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.insertSubject(
      SubjectsCompanion.insert(
        id: 's',
        classId: 'c',
        name: 'Subject',
        createdAt: now,
        updatedAt: now,
      ),
    );
    for (final id in ['one', 'two']) {
      await db.insertLesson(
        LessonsCompanion.insert(
          id: id,
          subjectId: 's',
          name: id,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  });

  tearDown(() async {
    await db.close();
    StudyVaultPaths.useLibraryRoot(null);
    await root.delete(recursive: true);
  });

  PlatformFile pick(String name, int value) {
    final source = File('${root.path}/$value-$name')..writeAsBytesSync([value]);
    return PlatformFile(name: name, size: 1, path: source.path);
  }

  test(
    'single and multi-select append independent copies to the chosen lesson',
    () async {
      final first = pick('شرح.MP4', 1);
      await importLessonVideos(db, lessonId: 'one', files: [first]);
      await importLessonVideos(
        db,
        lessonId: 'one',
        files: [pick('شرح.MP4', 2), pick('End.webm', 3)],
      );
      await importLessonVideos(db, lessonId: 'two', files: [first]);
      await File(first.path!).delete();

      final videos = await db.watchMaterialsForLesson('one').first;
      expect(videos.map((m) => m.sortOrder), [0, 1, 2]);
      expect(videos.map((m) => m.originalFileName), [
        'شرح.MP4',
        'شرح.MP4',
        'End.webm',
      ]);
      expect(videos.map((m) => m.storedFileName).toSet(), hasLength(3));
      expect(videos.map((m) => m.mimeType), [
        'video/mp4',
        'video/mp4',
        'video/webm',
      ]);
      for (final (index, video) in videos.indexed) {
        final copy = File(await materialAbsolutePath(video));
        expect(await copy.readAsBytes(), [index + 1]);
        expect(materialKindLabel(video.mimeType), 'Video');
        expect(isDocumentMimeType(video.mimeType), isFalse);
        expect(
          StudyNavigator.studyRouteForMime(video.mimeType),
          AppRoutes.videoStudy,
        );
      }
      final other = (await db.watchMaterialsForLesson('two').first).single;
      expect(await File(await materialAbsolutePath(other)).readAsBytes(), [1]);
    },
  );

  test(
    'a failed selection leaves existing attachments and source files intact',
    () async {
      final first = pick('one.mp4', 1);
      await importLessonVideos(db, lessonId: 'one', files: [first]);
      final missing = pick('missing.mkv', 2);
      await File(missing.path!).delete();
      await expectLater(
        importLessonVideos(db, lessonId: 'one', files: [first, missing]),
        throwsA(isA<FileSystemException>()),
      );
      expect(await File(first.path!).exists(), isTrue);
      final stored = (await db.watchMaterialsForLesson('one').first).single;
      final dir = await MaterialStorage.lessonDir('one');
      expect(dir.listSync().single.path, await materialAbsolutePath(stored));
    },
  );

  test(
    'invalid selections and deleted lessons never create attachments',
    () async {
      final video = pick('intro.mp4', 1);
      for (final invalid in [
        pick('notes.pdf', 2),
        PlatformFile(name: 'empty.mp4', path: video.path, size: 0),
        PlatformFile(name: 'changed.mp4', path: video.path, size: 10),
        PlatformFile(name: 'inaccessible.mp4', size: 1),
      ]) {
        await expectLater(
          importLessonVideos(db, lessonId: 'one', files: [video, invalid]),
          throwsFormatException,
        );
      }
      await expectLater(
        importLessonVideos(db, lessonId: 'gone', files: [video]),
        throwsFormatException,
      );
      expect(await db.watchMaterialsForLesson('one').first, isEmpty);
      expect((await MaterialStorage.lessonDir('one')).listSync(), isEmpty);
      expect(await File(video.path!).readAsBytes(), [1]);
    },
  );

  test('an insert failure rolls back both metadata and video files', () async {
    await db.customStatement("""
      CREATE TRIGGER reject_second BEFORE INSERT ON lesson_materials
      WHEN NEW.sort_order = 1 BEGIN SELECT RAISE(ABORT, 'test failure'); END
    """);
    await expectLater(
      importLessonVideos(
        db,
        lessonId: 'one',
        files: [pick('intro.mp4', 1), pick('demo.mp4', 2)],
      ),
      throwsA(isA<Exception>()),
    );
    expect(await db.watchMaterialsForLesson('one').first, isEmpty);
    expect((await MaterialStorage.lessonDir('one')).listSync(), isEmpty);
  });
}
