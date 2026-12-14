import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault/core/database/database_provider.dart';
import 'package:study_vault/features/lessons/data/materials_providers.dart';
import 'package:study_vault/features/pdf_ai_materials/data/pdf_ai_material_providers.dart';
import 'package:study_vault/features/pdf_ai_materials/data/pdf_ai_preferred_store.dart';
import 'package:study_vault/features/pdf_ai_materials/domain/pdf_ai_versioning.dart';
import 'package:study_vault/features/pdf_ai_materials/presentation/pdf_ai_material_reader_screen.dart';
import 'package:study_vault/features/pdf_ai_materials/presentation/pdf_ai_materials_panel.dart';
import 'package:study_vault/features/ai_assistant/domain/ai_execution_selection.dart';
import 'helpers/ai_selection_helpers.dart';
import 'package:study_vault/core/database/app_database.dart';
import 'package:study_vault/core/markdown/chart_spec.dart';
import 'package:study_vault/features/ai_assistant/domain/ai_exceptions.dart';
import 'package:study_vault/features/ai_assistant/domain/ai_token_usage.dart';
import 'package:study_vault/features/ai_questions/domain/question_source.dart';
import 'package:study_vault/features/pdf_ai_materials/domain/pdf_ai_material_models.dart';
import 'package:study_vault/features/pdf_ai_materials/services/pdf_ai_material_service.dart';
import 'package:study_vault/features/reference_books/data/book_providers.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  group('PDF AI prompt structure', () {
    test('all six generation types have distinct typed instructions', () {
      final instructions = {
        for (final type in PdfAiMaterialType.values)
          type.storageValue: type.generationInstruction,
      };

      expect(instructions, hasLength(6));
      expect(instructions['slideshow'], contains('<!-- slide -->'));
      expect(instructions['mental_blueprint'], contains('Persian'));
      expect(
        instructions['mental_blueprint'],
        contains('blueprint before the bricks'),
      );
      expect(instructions['mental_blueprint'], contains('Main Topic'));
      expect(instructions['mental_blueprint'], contains('Prerequisites'));
      expect(instructions['mental_blueprint'], contains('right-to-left'));
      expect(instructions['mental_blueprint'], contains('backticks'));
      expect(instructions['summary'], contains('concise'));
      expect(instructions['explanation'], contains('university student'));
      expect(instructions['deep_explanation'], contains('first principles'));
      expect(instructions['real_world_examples'], contains('## Topic map'));
      expect(instructions['real_world_examples'], contains('**Scenario**'));
      expect(
        instructions['real_world_examples'],
        contains('do not re-teach the theory'),
      );
      expect(
        PdfAiMaterialTypeX.fromStorage('mental_blueprint'),
        PdfAiMaterialType.mentalBlueprint,
      );
      expect(
        PdfAiMaterialTypeX.fromStorage('real_world_examples'),
        PdfAiMaterialType.realWorldExamples,
      );
      expect(
        PdfAiMaterialType.summary.maxOutputTokens,
        lessThan(PdfAiMaterialType.explanation.maxOutputTokens),
      );
      expect(
        PdfAiMaterialType.explanation.maxOutputTokens,
        lessThan(PdfAiMaterialType.deepExplanation.maxOutputTokens),
      );
      expect(
        PdfAiPromptBuilder.messages(
          stableDocument: 'DOCUMENT: Test',
          type: PdfAiMaterialType.summary,
          userStyle: 'STYLE:\n- keep EN terms',
        ).first['content'],
        contains('STYLE:\n- keep EN terms'),
      );
    });

    test('each type has a copiable external JSON instruction', () {
      for (final type in PdfAiMaterialType.values) {
        final instruction = PdfAiPromptBuilder.externalInstruction(
          type: type,
          pdfTitle: 'Lecture 1',
        );
        expect(instruction, contains(type.generationInstruction));
        expect(instruction, contains(ChartSpec.promptInstruction));
        expect(instruction, contains('"format": "study-vault-pdf-ai"'));
        expect(instruction, contains('"type": "${type.storageValue}"'));
        expect(instruction, contains('"type":"${type.storageValue}"'));
        expect(instruction, isNot(contains('<type>')));
        expect(instruction, contains('"content"'));
        expect(instruction, contains('from "Lecture 1"'));
        expect(instruction, contains('OUTPUT CONTRACT'));
        expect(instruction, contains('Never an object, array, or nested tree'));
        expect(instruction, contains(r'every " as \"'));
        expect(
          instruction,
          contains('controls factual claims and topic scope'),
        );
        expect(
          instruction,
          contains('clearly hypothetical examples are allowed'),
        );
      }
      expect(PdfAiPromptBuilder.systemMessage, contains('Avoid fluff'));
      expect(
        PdfAiMaterialType.deepExplanation.generationInstruction,
        contains('do not invent a new curriculum'),
      );
    });

    test('manual JSON extracts typed content and fenced payloads', () {
      expect(
        PdfAiManualJson.extractMarkdown(
          '{"content":"# Summary"}',
          PdfAiMaterialType.summary,
        ),
        '# Summary',
      );
      expect(
        PdfAiManualJson.extractMarkdown('''
```json
{"study_materials":{"explanation":"Teach this."}}
```
''', PdfAiMaterialType.explanation),
        'Teach this.',
      );
      expect(
        PdfAiManualJson.extractMarkdown(
          '{"format":"study-vault-pdf-ai","type":"summary","content":"Kept"}',
          PdfAiMaterialType.summary,
        ),
        'Kept',
      );
    });

    test('manual JSON recovers broken escaping and paste wrappers', () {
      expect(
        PdfAiManualJson.extractMarkdown(
          '{"format":"study-vault-pdf-ai","type":"deep_explanation",'
          '"content":"# Title\\n\\nSay \\"hi\\" and use "raw quotes" safely."}',
          PdfAiMaterialType.deepExplanation,
        ),
        '# Title\n\nSay "hi" and use "raw quotes" safely.',
      );
      expect(
        PdfAiManualJson.extractMarkdown(
          'From: ai@example.com\n\n'
          '```json\n'
          '{"type":"summary","content":"Line one\\nLine "two" done.",}\n'
          '```\n',
          PdfAiMaterialType.summary,
        ),
        'Line one\nLine "two" done.',
      );
      expect(
        () => PdfAiManualJson.extractMarkdown(
          '{"format":"study-vault-pdf-ai","type":"deep_explanation",'
          '"content":{"nested":true}}',
          PdfAiMaterialType.deepExplanation,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('manual JSON recovery preserves code fences and LaTeX', () {
      final recovered = PdfAiManualJson.extractMarkdown(r'''
Email header
{"format":"study-vault-pdf-ai","type":"deep_explanation","content":"# Formula

\beta + \frac{a}{b} explains "the result".

```dart
void main() { print("kept"); }
```

The token ,} must remain.",}
Email footer
''', PdfAiMaterialType.deepExplanation);

      expect(recovered, contains(r'\beta + \frac{a}{b}'));
      expect(recovered, contains('"the result"'));
      expect(recovered, contains('```dart'));
      expect(recovered, contains('void main() { print("kept"); }'));
      expect(recovered, contains('The token ,} must remain.'));
    });

    test('version picker opens the default instead of the latest', () {
      PdfAiMaterial row({required String id, required int version}) {
        return PdfAiMaterial(
          id: id,
          materialId: 'pdf-1',
          type: PdfAiMaterialType.summary.storageValue,
          content: id,
          version: version,
          generatedAt: DateTime(2026, 1, version),
          sourceFingerprint: 'fp',
        );
      }

      final materials = [
        row(id: 'new', version: 2),
        row(id: 'old', version: 1),
      ];
      expect(
        PdfAiVersionPicker.pick(
          materials: materials,
          type: PdfAiMaterialType.summary,
        )?.id,
        'new',
      );
      expect(
        PdfAiVersionPicker.pick(
          materials: materials,
          type: PdfAiMaterialType.summary,
          preferredId: 'old',
        )?.id,
        'old',
      );
      expect(
        PdfAiVersionPicker.pick(
          materials: materials,
          type: PdfAiMaterialType.summary,
          selectedId: 'new',
          preferredId: 'old',
        )?.id,
        'new',
      );
    });

    test('slideshow splits slides and accepts heading-only fallbacks', () {
      expect(
        PdfAiSlideDeck.parse(
          '# Slide 1: Start\nIntro\n<!-- slide -->\n# Slide 2: Finish\nDone',
        ),
        ['# Slide 1: Start\nIntro', '# Slide 2: Finish\nDone'],
      );
      expect(
        PdfAiSlideDeck.parse(
          '# Slide 1: Start\nIntro\n# Slide 2: Finish\nDone',
        ),
        ['# Slide 1: Start\nIntro', '# Slide 2: Finish\nDone'],
      );
    });

    test('system and stable document prefixes are identical across modes', () {
      const document = 'DOCUMENT: Test\n\n--- Page 1 ---\nContent';
      final prompts = [
        for (final type in PdfAiMaterialType.values)
          PdfAiPromptBuilder.messages(stableDocument: document, type: type),
      ];

      for (final prompt in prompts.skip(1)) {
        expect(prompt[0], prompts.first[0]);
        expect(prompt[1], prompts.first[1]);
      }
      expect(
        prompts.map((prompt) => prompt[2]['content']).toSet(),
        hasLength(PdfAiMaterialType.values.length),
      );
      final custom = PdfAiPromptBuilder.messages(
        stableDocument: document,
        type: PdfAiMaterialType.summary,
        customInstruction: 'Focus on formulas.',
      );
      expect(custom[0], prompts.first[0]);
      expect(custom[1], prompts.first[1]);
      expect(custom[2]['content'], endsWith('Focus on formulas.'));
    });

    test(
      'reformat prompt keeps current text and asks only for format alignment',
      () {
        const pasted = '## Messy heading\n\n```mermaid\ngraph TD; A-->B;\n```';
        final prompt = PdfAiPromptBuilder.reformatMessages(
          type: PdfAiMaterialType.explanation,
          currentMarkdown: pasted,
          extraInstruction: 'Keep my heading names.',
        );

        expect(prompt[0]['content'], PdfAiPromptBuilder.systemMessage);
        expect(prompt[1]['content'], startsWith('CURRENT STUDY MATERIAL:'));
        expect(prompt[1]['content'], contains(pasted));
        expect(prompt[1]['content'], isNot(contains('DOCUMENT:')));
        expect(prompt[2]['content'], startsWith('REFORMAT REQUEST:'));
        expect(prompt[2]['content'], contains('Keep every fact'));
        expect(prompt[2]['content'], contains(ChartSpec.promptInstruction));
        expect(prompt[2]['content'], contains('Keep my heading names.'));
        expect(
          prompt[2]['content'],
          contains(PdfAiMaterialType.explanation.generationInstruction),
        );
      },
    );

    test(
      'document representation is ordered, deterministic, and fingerprinted',
      () {
        final first = PdfDocumentRepresentation.build(
          title: 'Lecture',
          pages: const [
            SourcePageText(pageNumber: 2, text: 'Second'),
            SourcePageText(pageNumber: 1, text: 'First'),
          ],
        );
        final same = PdfDocumentRepresentation.build(
          title: 'Lecture',
          pages: const [
            SourcePageText(pageNumber: 1, text: 'First'),
            SourcePageText(pageNumber: 2, text: 'Second'),
          ],
        );
        final changed = PdfDocumentRepresentation.build(
          title: 'Lecture',
          pages: const [
            SourcePageText(pageNumber: 1, text: 'Changed'),
            SourcePageText(pageNumber: 2, text: 'Second'),
          ],
        );

        expect(first.stableDocument, same.stableDocument);
        expect(first.sourceFingerprint, same.sourceFingerprint);
        expect(first.sourceFingerprint, isNot(changed.sourceFingerprint));
        expect(
          first.stableDocument.indexOf('Page 1'),
          lessThan(first.stableDocument.indexOf('Page 2')),
        );
      },
    );
  });

  group('PDF AI material persistence', () {
    late AppDatabase db;
    late _FakeTextSource source;
    late _FakeCompletionClient client;
    late PdfAiMaterialService service;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      await _seedMaterial(db);
      source = _FakeTextSource([
        const SourcePageText(pageNumber: 1, text: 'Alpha'),
        const SourcePageText(pageNumber: 2, text: 'Beta'),
      ]);
      client = _FakeCompletionClient();
      service = PdfAiMaterialService(db, client, textSource: source);
    });

    tearDown(() => db.close());

    testWidgets(
      'Summary Explanation and Deep Explanation retain independent positions',
      (tester) async {
        final types = [
          PdfAiMaterialType.summary,
          PdfAiMaterialType.explanation,
          PdfAiMaterialType.deepExplanation,
        ];
        for (final type in types) {
          client.outputs.add(
            List.generate(
              35,
              (index) =>
                  '## ${type.shortName} section $index\n\n${'Long study paragraph. ' * 45}\n\n',
            ).join(),
          );
        }
        final materials = await tester.runAsync(
          () async => [
            for (final type in types) await _generate(service, type: type),
          ],
        );
        await _pumpReader(tester, db, materials!, panel: true);
        final offsets = <PdfAiMaterialType, double>{};
        for (var i = 0; i < types.length; i++) {
          await tester.tap(find.text(types[i].shortName).first);
          await tester.pumpAndSettle();
          final list = find.byType(ListView).first;
          await tester.drag(list, Offset(0, -800.0 * (i + 1)));
          await tester.pump();
          offsets[types[i]] = tester.widget<ListView>(list).controller!.offset;
          expect(offsets[types[i]], greaterThan(500));
        }
        for (final type in types) {
          await tester.tap(find.text(type.shortName).first);
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<ListView>(find.byType(ListView).first)
                .controller!
                .offset,
            closeTo(offsets[type]!, 2),
          );
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets('slideshow remembers its slide after switching material tabs', (
      tester,
    ) async {
      client.outputs.add(
        '## Slide 1\nFirst slide.\n<!-- slide -->\n## Slide 2\nSecond slide.\n<!-- slide -->\n## Slide 3\nThird slide.',
      );
      final slides = await tester.runAsync(
        () => _generate(service, type: PdfAiMaterialType.slideshow),
      );
      await _pumpReader(tester, db, [slides!], panel: true);
      final tab = find.text(PdfAiMaterialType.slideshow.shortName).first;
      await tester.ensureVisible(tab);
      await tester.tap(tab);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Next slide'));
      await tester.pumpAndSettle();
      final page = tester
          .widget<PageView>(find.byType(PageView))
          .controller!
          .page!
          .round();
      expect(page, greaterThan(0));
      await tester.ensureVisible(find.text('Document Summary').first);
      await tester.tap(find.text('Document Summary').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(tab);
      await tester.tap(tab);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<PageView>(find.byType(PageView))
            .controller!
            .page!
            .round(),
        page,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('reader opens switchable materials without losing its place', (
      tester,
    ) async {
      client.outputs.addAll([
        List.generate(80, (i) => 'Summary paragraph $i.\n\n').join(),
        'A saved real-world example.',
      ]);
      final materials = await tester.runAsync(
        () async => [
          await _generate(service),
          await _generate(service, type: PdfAiMaterialType.realWorldExamples),
        ],
      );
      await _pumpReader(tester, db, materials!, panel: true);
      final summaryList = find.byType(ListView).first;
      await tester.drag(summaryList, const Offset(0, -400));
      await tester.pumpAndSettle();
      final controller = tester.widget<ListView>(summaryList).controller!;
      final offset = controller.offset;
      expect(offset, greaterThan(0));

      final examplesTab = find
          .text(PdfAiMaterialType.realWorldExamples.shortName)
          .first;
      await tester.ensureVisible(examplesTab);
      await tester.tap(examplesTab);
      await tester.pumpAndSettle();
      expect(find.text('A saved real-world example.'), findsOneWidget);
      final summaryTab = find.text('Document Summary').first;
      await tester.ensureVisible(summaryTab);
      await tester.tap(summaryTab);
      await tester.pumpAndSettle();
      final restored = tester
          .widget<ListView>(find.byType(ListView).first)
          .controller!;
      expect(restored.offset, closeTo(offset, 2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('reader controls fit a narrow screen and open history', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      client.outputs.add('A short summary.');
      final summary = await tester.runAsync(() => _generate(service));
      await _pumpReader(tester, db, [summary!]);
      expect(find.byTooltip('Download Markdown'), findsOneWidget);
      expect(find.byTooltip('Version options'), findsOneWidget);
      expect(find.byTooltip('History'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('History'));
      await tester.pumpAndSettle();
      expect(find.text('Document Summary History'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('missing examples require explicit generation in their tab', (
      tester,
    ) async {
      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      client.outputs.add('A short summary.');
      final summary = await tester.runAsync(() => _generate(service));
      await _pumpReader(tester, db, [summary!], panel: true);
      final calls = client.messages.length;
      await tester.ensureVisible(
        find.text(PdfAiMaterialType.realWorldExamples.shortName).first,
      );
      await tester.tap(
        find.text(PdfAiMaterialType.realWorldExamples.shortName).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Real-World Examples has not been generated yet.'),
        findsOneWidget,
      );
      expect(find.widgetWithText(FilledButton, 'Generate'), findsOneWidget);
      expect(client.messages.length, calls);
      await tester.tap(find.text('Copy instruction'));
      await tester.pumpAndSettle();
      expect(
        copied,
        PdfAiPromptBuilder.externalInstruction(
          type: PdfAiMaterialType.realWorldExamples,
          pdfTitle: 'PDF',
        ),
      );
      await tester.ensureVisible(find.text('Document Summary').first);
      await tester.tap(find.text('Document Summary').first);
      await tester.pumpAndSettle();
      expect(find.text('A short summary.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('regenerate dialog offers a reformat-only option', (
      tester,
    ) async {
      client.outputs.add('A short summary.');
      final summary = await tester.runAsync(() => _generate(service));
      await _pumpReader(tester, db, [summary!]);
      final regenerate = find.text('Regenerate');
      await tester.ensureVisible(regenerate);
      await tester.tap(regenerate);
      await tester.pumpAndSettle();
      expect(find.text('Reformat only'), findsOneWidget);
      expect(find.text('Shorter'), findsOneWidget);
      expect(find.text('More detailed'), findsOneWidget);
      expect(find.text('Focus on formulas'), findsOneWidget);
      await tester.tap(find.text('Reformat only'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Keep every fact'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('version menu can set a default and add JSON', (tester) async {
      client.outputs.add('A short summary.');
      final summary = await tester.runAsync(() => _generate(service));
      await _pumpReader(tester, db, [summary!], importService: service);
      await tester.tap(find.byTooltip('Version options'));
      await tester.pumpAndSettle();
      expect(find.text('Make this the default'), findsOneWidget);
      expect(find.text('Add from JSON'), findsOneWidget);
      expect(find.text('Delete this version'), findsOneWidget);
      await tester.tap(find.text('Add from JSON'));
      await tester.pumpAndSettle();
      expect(find.text('Copy instruction'), findsOneWidget);
      expect(find.text('Add Document Summary from JSON'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Version options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add from JSON'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        '{"type":"summary","content":"Imported summary."}',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
      final history = await tester.runAsync(
        () => db
            .watchPdfAiMaterials('pdf-1')
            .firstWhere((items) => items.length == 2)
            .timeout(const Duration(seconds: 3)),
      );
      final imported = history!.singleWhere((item) => item.version == 2);
      expect(imported.type, summary.type);
      expect(imported.sourceFingerprint, summary.sourceFingerprint);
      expect(imported.content, 'Imported summary.');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    test('regeneration preserves versions and newest loads first', () async {
      client.outputs.addAll(['Version one', 'Version two']);
      final first = await _generate(service);
      final second = await _generate(service);
      final history = await service.history(
        materialId: 'pdf-1',
        type: PdfAiMaterialType.summary,
      );

      expect(first.version, 1);
      expect(second.version, 2);
      expect(history.map((item) => item.version), [2, 1]);
      expect(history.map((item) => item.content), [
        'Version two',
        'Version one',
      ]);
    });

    test('reformat uses current content and skips a new PDF extract', () async {
      client.outputs.addAll(['Original pasted notes', 'Aligned markdown']);
      final original = await _generate(service);
      final extractsAfterGenerate = source.extractCount;

      final reformatted = await service.generate(
        materialId: 'pdf-1',
        title: 'PDF',
        filePath: '/fake.pdf',
        type: PdfAiMaterialType.summary,
        selection: testDeepSeekSelection(),
        customInstruction: 'Keep my heading names.',
        storedInstruction: 'Reformat only\nKeep my heading names.',
        reformatSource: original.content,
        reuseSourceFingerprint: original.sourceFingerprint,
      );

      expect(source.extractCount, extractsAfterGenerate);
      expect(reformatted.version, 2);
      expect(reformatted.content, 'Aligned markdown');
      expect(reformatted.sourceFingerprint, original.sourceFingerprint);
      expect(
        reformatted.customInstruction,
        'Reformat only\nKeep my heading names.',
      );
      expect(client.messages.last[1]['content'], contains(original.content));
      expect(
        client.messages.last.last['content'],
        startsWith('REFORMAT REQUEST:'),
      );
      expect(
        client.messages.last.last['content'],
        isNot(contains('DOCUMENT: PDF')),
      );
    });

    test(
      'manual edits persist as new versions without an AI request',
      () async {
        for (final type in PdfAiMaterialType.values) {
          client.outputs.add('Original ${type.name}');
          final original = await _generate(service, type: type);
          final callsBeforeEdit = client.messages.length;
          final edited = await service.editVersion(
            original: original,
            content: '  Corrected ${type.name}  ',
          );
          final history = await service.history(
            materialId: 'pdf-1',
            type: type,
          );

          expect(edited.version, 2);
          expect(history.map((item) => item.content), [
            'Corrected ${type.name}',
            'Original ${type.name}',
          ]);
          expect(client.messages, hasLength(callsBeforeEdit));
          expect(edited.provider, isNull);
        }
      },
    );

    test('usage and cache metrics persist with every version', () async {
      client.outputs.add('Summary');
      client.usage = const AiTokenUsage(
        promptTokens: 100,
        completionTokens: 20,
        totalTokens: 120,
        cacheHitTokens: 80,
        cacheMissTokens: 20,
      );

      final saved = await _generate(service);

      expect(saved.provider, 'deepseek');
      expect(saved.model, 'deepseek-flash');
      expect(saved.promptTokens, 100);
      expect(saved.completionTokens, 20);
      expect(saved.totalTokens, 120);
      expect(saved.cacheHitTokens, 80);
      expect(saved.cacheMissTokens, 20);
    });

    test('missing usage still saves a completed generation', () async {
      client.outputs.add('No usage response');
      client.usage = null;

      final saved = await _generate(service);

      expect(saved.content, 'No usage response');
      expect(saved.promptTokens, isNull);
      expect(saved.totalTokens, isNull);
      expect(saved.provider, 'deepseek');
      expect(saved.model, 'deepseek-flash');
    });

    test('changed extracted content is detectable by fingerprint', () async {
      client.outputs.add('First');
      final saved = await _generate(service);
      source.pages = [
        const SourcePageText(pageNumber: 1, text: 'Changed source'),
      ];

      final currentFingerprint = await service.sourceFingerprint(
        title: 'PDF',
        filePath: '/fake.pdf',
      );

      expect(saved.sourceFingerprint, isNot(currentFingerprint));
    });

    test('failed regeneration leaves previous version current', () async {
      client.outputs.add('Good version');
      await _generate(service);
      client.failure = const AiServerException('failed');

      await expectLater(_generate(service), throwsA(isA<AiServerException>()));
      final history = await service.history(
        materialId: 'pdf-1',
        type: PdfAiMaterialType.summary,
      );

      expect(history, hasLength(1));
      expect(history.single.version, 1);
      expect(history.single.content, 'Good version');
    });

    test('duplicate taps cannot start the same generation twice', () async {
      client.outputs.add('Only response');
      client.gate = Completer<void>();
      final first = _generate(service);
      while (client.messages.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }

      await expectLater(_generate(service), throwsA(isA<StateError>()));
      client.gate!.complete();
      await first;

      final history = await service.history(
        materialId: 'pdf-1',
        type: PdfAiMaterialType.summary,
      );
      expect(history, hasLength(1));
    });

    test('deleting one version keeps the PDF and other versions', () async {
      client.outputs.addAll(['One', 'Two']);
      final first = await _generate(service);
      await _generate(service);

      await service.deleteVersion(first.id);

      expect(await db.getMaterialById('pdf-1'), isNotNull);
      final history = await service.history(
        materialId: 'pdf-1',
        type: PdfAiMaterialType.summary,
      );
      expect(history, hasLength(1));
      expect(history.single.version, 2);
    });

    test(
      'manual JSON import stores a new version without calling AI',
      () async {
        final saved = await service.importManual(
          materialId: 'pdf-1',
          type: PdfAiMaterialType.explanation,
          content: '# From ChatGPT',
        );
        expect(saved.provider, 'manual');
        expect(saved.model, 'json_import');
        expect(saved.content, '# From ChatGPT');
        expect(saved.version, 1);
        expect(client.messages, isEmpty);
      },
    );

    test('deleting the source PDF cascades its generated materials', () async {
      client.outputs.add('One');
      await _generate(service);

      await db.deleteLessonMaterial('pdf-1');

      final history = await service.history(
        materialId: 'pdf-1',
        type: PdfAiMaterialType.summary,
      );
      expect(history, isEmpty);
    });

    test(
      'large documents use every chunk and aggregate request usage',
      () async {
        final largeText = List.filled(270000, 'x').join();
        source.pages = [SourcePageText(pageNumber: 1, text: largeText)];
        client.dynamicDigestMode = true;
        client.usage = const AiTokenUsage(
          promptTokens: 10,
          completionTokens: 2,
          totalTokens: 12,
          cacheHitTokens: 4,
          cacheMissTokens: 6,
        );

        final saved = await _generate(service);
        final chunkCalls = client.messages.where(
          (messages) =>
              messages.last['content']!.startsWith('This is source segment'),
        );
        final finalDocument = client.messages.last[1]['content']!;

        expect(chunkCalls.length, greaterThan(1));
        for (var i = 1; i <= chunkCalls.length; i++) {
          expect(finalDocument, contains('DIGEST-$i'));
        }
        expect(saved.promptTokens, 10 * client.messages.length);
        expect(saved.completionTokens, 2 * client.messages.length);
        expect(saved.totalTokens, 12 * client.messages.length);
        expect(saved.cacheHitTokens, 4 * client.messages.length);
        expect(saved.cacheMissTokens, 6 * client.messages.length);
      },
    );
  });
}

Future<void> _pumpReader(
  WidgetTester tester,
  AppDatabase db,
  List<PdfAiMaterial> materials, {
  bool panel = false,
  PdfAiMaterialService? importService,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        if (importService != null)
          pdfAiMaterialServiceProvider.overrideWithValue(importService),
        pdfAiPreferredStoreProvider.overrideWithValue(
          MemoryPdfAiPreferredStore(),
        ),
        pdfAiMaterialsProvider(
          'pdf-1',
        ).overrideWith((ref) => Stream.value(materials)),
        materialsForLessonProvider(
          'lesson-1',
        ).overrideWith((ref) => Stream.value([])),
        materialBookLinksProvider.overrideWith(
          (ref, id) => Stream.value(const []),
        ),
      ],
      child: MaterialApp(
        home: panel
            ? Scaffold(
                body: PdfAiMaterialsPanel(
                  materialId: 'pdf-1',
                  title: 'PDF',
                  filePath: '/fake.pdf',
                  onClose: () {},
                ),
              )
            : const PdfAiMaterialReaderScreen(
                materialId: 'pdf-1',
                pdfTitle: 'PDF',
                filePath: '/fake.pdf',
                type: PdfAiMaterialType.summary,
              ),
      ),
    ),
  );
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

Future<PdfAiMaterial> _generate(
  PdfAiMaterialService service, {
  PdfAiMaterialType type = PdfAiMaterialType.summary,
}) {
  return service.generate(
    materialId: 'pdf-1',
    title: 'PDF',
    filePath: '/fake.pdf',
    type: type,
    selection: testDeepSeekSelection(),
  );
}

Future<void> _seedMaterial(AppDatabase db) async {
  final now = DateTime(2026);
  await db.insertClass(
    ClassesCompanion.insert(
      id: 'class-1',
      name: 'Class',
      createdAt: now,
      updatedAt: now,
    ),
  );
  await db.insertSubject(
    SubjectsCompanion.insert(
      id: 'subject-1',
      classId: 'class-1',
      name: 'Subject',
      createdAt: now,
      updatedAt: now,
    ),
  );
  await db.insertLesson(
    LessonsCompanion.insert(
      id: 'lesson-1',
      subjectId: 'subject-1',
      name: 'Lesson',
      createdAt: now,
      updatedAt: now,
    ),
  );
  await db.insertLessonMaterial(
    LessonMaterialsCompanion.insert(
      id: 'pdf-1',
      lessonId: 'lesson-1',
      title: 'PDF',
      originalFileName: 'pdf.pdf',
      storedFileName: 'pdf.pdf',
      createdAt: now,
      updatedAt: now,
    ),
  );
}

class _FakeTextSource implements PdfDocumentTextSource {
  _FakeTextSource(this.pages);

  List<SourcePageText> pages;
  int extractCount = 0;

  @override
  Future<List<SourcePageText>> extractAllPages(String filePath) async {
    extractCount++;
    return pages;
  }
}

class _FakeCompletionClient implements PdfAiCompletionClient {
  final List<String> outputs = [];
  final List<List<Map<String, String>>> messages = [];
  AiTokenUsage? usage = const AiTokenUsage(
    promptTokens: 10,
    completionTokens: 2,
    totalTokens: 12,
    cacheHitTokens: 4,
    cacheMissTokens: 6,
  );
  Object? failure;
  bool dynamicDigestMode = false;
  Completer<void>? gate;
  int _digestCount = 0;

  @override
  Future<PdfAiCompletion> complete({
    required List<Map<String, String>> messages,
    required int maxOutputTokens,
    required AiExecutionSelection selection,
    void Function(String partialText)? onPartialText,
  }) async {
    this.messages.add(messages);
    final error = failure;
    if (error != null) throw error;
    await gate?.future;
    final isDigest = messages.last['content']!.startsWith(
      'This is source segment',
    );
    final output = dynamicDigestMode
        ? isDigest
              ? 'DIGEST-${++_digestCount}'
              : 'FINAL'
        : outputs.removeAt(0);
    return PdfAiCompletion(
      markdown: output,
      provider: 'deepseek',
      model: 'deepseek-flash',
      usage: usage,
    );
  }
}
