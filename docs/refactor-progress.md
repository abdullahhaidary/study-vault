# StudyDesk refactoring progress

Refactor one small part at a time. Reuse the components StudyDesk already has, then share a new component only when two real callers need the same behavior. Keep each change small enough to review and revert on its own.

## Current progress

- **Baseline** — Review navigation, summary labels, and Advanced Settings were reorganized. That work is separate from the component refactors below.
- **Next** — Z. Smoke-check the main screens and run the combined tests for the touched features.
- **Progress** — 23 completed, 2 skipped, 1 pending. All unchecked entries are proposals. If inspection shows a shared component would make the callers harder to read, mark the entry **skipped** and record why.

## How to work through one item

1. Read the current widget and its callers. Write down the screens and behaviors the change must cover, including loading, errors, cancellation, accessibility, and narrow or desktop layout when relevant.
2. Try the existing project component first. Plain Flutter and a few readable lines are also fine. Keep data loading, navigation, and feature decisions in the screen unless those behaviors are genuinely shared.
3. Make one change and read the diff in context. A good shared widget has a concrete name, a short constructor, and obvious callers. If it needs caller-specific flags, keep those decisions at the call sites.
4. Run the targeted `flutter test --no-pub` checks listed for the item, `flutter analyze` for Dart changes as required by `AGENTS.md`, and `git diff --check`. Use in-memory databases and temporary files. Add a small regression test when existing coverage misses new behavior.
5. Mark the item done after checking both callers. Add a dated log entry with the files changed, checks and results, and any known limitation. Pick up the next item in a separate pass.

## A to Z checklist

Test filenames below are relative to `test/`.

### Shared UI

| Item | Small change | Existing check |
| --- | --- | --- |
| [x] A. Loading indicators | Use `AppLoading` for full-body loading in Recent Reviews and the flashcard list. Keep the existing loading conditions and all other states. | `desktop_layout_test.dart` |
| [x] B. Empty states | Compare the empty states in the flashcard list and Books shelf. Reuse `EmptyState` where it fits, with each screen’s own copy and action. | `desktop_layout_test.dart`, `reference_books_test.dart` |
| [x] C. Content width | Use `ContentContainer` for the Review hub and Settings with explicit width and the existing list padding. | `desktop_layout_test.dart` |
| [x] D. Search width | Use one `ContentContainer` for Search’s input, filters, and results. | `desktop_layout_test.dart`, `search_favorites_categories_test.dart`, `file_search_test.dart` |
| [x] E. Adaptive lists | Reuse `ResponsiveGrid` inside `AdaptiveItemList` for desktop layout. Verify ordering and tap targets at desktop and compact widths. | `desktop_layout_test.dart`, `library_reorder_test.dart` |
| [x] F. Group headers | Verified that the class and subject pages already use `GroupSectionHeader` with local menu and reorder callbacks. | `library_reorder_test.dart` |
| [x] G. Delete confirmations | Class, subject, and lesson screens already use `confirmDelete`. Adopt it in the image gallery with the existing warning and Remove label. | `image_gallery_test.dart`, `library_reorder_test.dart`, `database_test.dart` |

### Readers and review

| Item | Small change | Existing check |
| --- | --- | --- |
| [x] H. Review links (skipped) | Both readers use `openReviewSetup`. Their entries are available without waiting for a pin count, while `ReviewEntryButton` depends on the count. | `study_review_test.dart`, `image_gallery_test.dart` |
| [x] I. Bookmark actions (skipped) | The lesson PDF dock toggles bookmarks and shows their current state. The book reader adds a bookmark from an app-bar action. | `reference_books_test.dart`, `pdf_study_dock_test.dart` |
| [x] J. Download actions | Use `DownloadDocumentButton` in the Full Note screen with the existing Markdown request. | `document_download_test.dart`, `reference_books_test.dart`, `study_pin_editor_reader_test.dart` (Full Note export case) |
| [x] K. Image navigation | Keep the image counter and previous and next buttons in one method inside the reader. | `image_gallery_test.dart` |
| [x] L. Reading positions | Verified that PDF and Markdown already share `ReadingPositions` and keep viewport and scroll restoration in their respective paths. | `pdf_reader_position_test.dart`, `markdown_study_screen_test.dart`, `reading_positions_test.dart` |
| [x] M. Review actions | Use `ScheduleEntryActions` for the Review button and menu in both schedule rows and lesson pages. | `study_schedule_screen_test.dart`, `study_schedule_test.dart` |
| [x] N. Markdown rendering | Let `StudyMarkdown` supply the default style in Course Review and generated document sections. | `course_review_test.dart`, `chart_markdown_test.dart`, `pdf_ai_translation_reader_test.dart` |

### AI and import

| Item | Small change | Existing check |
| --- | --- | --- |
| [x] O. Material generation | Use the same model-picker and queue action in the AI materials sheet and panel. Queue the chosen model only after an explicit selection. | `pdf_ai_material_test.dart`, `ai_generation_queue_test.dart` |
| [x] P. Copy instructions | Use the same Copy Instruction action in the AI materials sheet and panel. | `pdf_ai_material_test.dart` |
| [x] Q. Generated material actions | Share the JSON dialog and version save across the sheet, panel, and reader. Each caller decides how to display the saved result. | `pdf_ai_material_test.dart`, `manual_entry_test.dart` |
| [x] R. Model selection | Use `pickAiModel` for generation and regeneration. Dismissal cancels the request, and readiness checks use the selected provider. | `ai_execution_selection_test.dart`, `ai_endpoint_profile_test.dart`, `ai_generation_queue_test.dart` |
| [x] S. Book AI requests | Verified that chapter generation and page explanations already use `pickBookAiRequest` with the requested page range. | `book_ai_providers_test.dart` |
| [x] T. Selection actions | Verified shared `SelectionAiToolbar` presentation. Readers retain their source-specific Save as Note and Make Flashcard callbacks. | `selection_ai_test.dart`, `markdown_study_screen_test.dart` |
| [x] U. Chat launch | Use one `AiChatNavigation.openChat` path for linked messages and new contextual drafts. | `ai_chat_reverse_refs_test.dart`, `study_workspace_test.dart` |

### Settings and final checks

| Item | Small change | Existing check |
| --- | --- | --- |
| [x] V. Settings controls | Use expanded dropdowns consistently in `AiSettingsSection`. | `desktop_layout_test.dart`, `ai_endpoint_profile_test.dart` |
| [x] W. API profile rows | Simplify connection status text and use one default model value for the label and action. | `ai_endpoint_profile_test.dart`, `ai_cache_regression_test.dart` |
| [x] X. Backup status | Use one busy-state definition for the create and restore controls, controller guards, and progress panel. | `backup_archive_test.dart`, `backup_restore_paths_test.dart` |
| [x] Y. Adoption check | Use `ContentContainer` to center and cap the reference bookshelf grid while keeping its list padding. | `reference_books_test.dart` |
| [ ] Z. Final review | Smoke-check the library, a reader, Review, AI Chat, and Settings. Compare phone and desktop navigation and run the combined tests for touched features. | `desktop_layout_test.dart` and the targeted tests recorded below |

## Progress log

| Date | Item | Files and outcome | Checks and follow-up |
| --- | --- | --- | --- |
| 2026-11-18 | Baseline | Recorded the refactor sequence. Start with Recent Reviews and the flashcard list. | The preceding navigation work passed focused checks. Separate older schema assertions in the quiz and chat-reference tests expected version 22 while the app uses 24. |
| 2026-11-18 | A. Loading indicators | `recent_reviews_screen.dart` and `flashcards_list_screen.dart` now use `AppLoading`. | All 8 desktop layout tests passed. `flutter analyze --no-pub` reported 8 existing informational findings outside these files. |
| 2026-11-18 | B. Empty states | `flashcards_list_screen.dart` now uses `EmptyState`, with a hint for making a card from selected PDF text. | All 26 desktop layout and reference book tests passed. `flutter analyze --no-pub` reported 8 existing informational findings outside the edited file. |
| 2026-11-18 | C. Content width | `review_hub_screen.dart` and `settings_screen.dart` use `ContentContainer`. `desktop_layout_test.dart` checks the desktop Review and phone Settings widths. | All 8 layout tests passed on retry. `flutter analyze --no-pub` reported 8 existing informational findings outside the edited files. |
| 2026-11-18 | D. Search width | `search_screen.dart` uses one width and horizontal padding for the whole body. `file_search_test.dart` checks field, scope chip, and result alignment at phone and desktop widths. | All 37 focused tests passed. `flutter analyze --no-pub` reported 8 existing informational findings outside the edited files. |
| 2026-11-18 | E. Adaptive lists | `desktop_frame.dart` now uses `ResponsiveGrid` for the desktop branch of `AdaptiveItemList`. My Classes and Books use the grid directly because they can show multiple columns on wide phones. | All 12 layout and reorder tests passed, including the new order and tap checks. `flutter analyze --no-pub` reported 8 existing informational findings outside the edited files. |
| 2026-11-18 | F. Group headers | Confirmed that `class_details_screen.dart` and `subject_details_screen.dart` already share the header. | Library reorder tests passed. |
| 2026-11-18 | G. Delete confirmations | `lesson_images_screen.dart` now uses `confirmDelete`. | Gallery, database, and reorder tests passed. The new cancel check verifies that the attachment record and file remain. |
| 2026-11-18 | H. Review links | Skipped. The readers share the setup launcher and keep their existing entry controls. | Study review and gallery tests passed. |
| 2026-11-18 | I. Bookmark actions | Skipped. The PDF dock and book app bar have different actions and states. | PDF dock and reference book tests passed. |
| 2026-11-18 | J. Download actions | `full_explanation_screen.dart` now uses `DownloadDocumentButton`. | Export tests and the new Full Note request check passed. A broader run found two existing pin-editor tests expecting obsolete labels. Across F–J, all 56 focused checks passed and Flutter analysis reported 8 existing informational findings outside the edited files. |
| 2026-11-18 | K. Image navigation | `image_study_screen.dart` keeps the counter and arrow controls together. | Gallery tests passed, including gestures and skipping missing images. |
| 2026-11-18 | L. Reading positions | Verified shared storage in the PDF and Markdown readers. | PDF viewport, Markdown scroll, and reading-position store tests passed. |
| 2026-11-18 | M. Review actions | Schedule and lesson rows use the same action widget in `schedule_actions.dart`. | Schedule UI and scheduling logic tests passed. A separate version-18 migration fixture fails with a duplicate `sort_order` column outside the edited files. |
| 2026-11-18 | N. Markdown rendering | Course Review and generated document sections use the shared renderer’s default style. | Course Review, chart, and Persian translation reader tests passed. |
| 2026-11-18 | O. Material generation | Sheet and panel share the model-picker and queue flow in `pdf_ai_queue_actions.dart`. | The regression test verifies dismissal queues nothing and selection records the chosen model. Across K–O, 116 tests passed and Flutter analysis reported 8 existing informational findings outside the edited files. |
| 2026-11-18 | P. Copy instructions | Sheet and panel use `copyPdfAiInstruction`. | The panel test checks that the clipboard contains the prompt for the selected material type and title. |
| 2026-11-18 | Q. Generated material actions | Sheet, panel, and reader use `importPdfAiMaterial`. | The reader test imports a new version and checks its type, content, and source fingerprint. |
| 2026-11-18 | R. Model selection | Generation and regeneration use `pickAiModel`. | The queue test dismisses the picker, then selects DeepSeek with only a DeepSeek key and checks the queued model. |
| 2026-11-18 | S. Book AI requests | Confirmed that chapter and page routes already share the picker. | Provider, mode, cancellation, and PDF page-range checks passed. |
| 2026-11-18 | T. Selection actions | Confirmed shared presentation and local reader ownership. | Selection and Markdown reader checks passed. Across P–T, all 109 focused tests passed and Flutter analysis reported 8 existing informational findings outside the edited files. |
| 2026-11-18 | U. Chat launch | Linked messages and new drafts share the workspace opener. | The new test checks message focus, draft text, source IDs, and attachment text. Chat-reference tests passed with the previously documented stale schema assertion excluded. |
| 2026-11-18 | V. Settings controls | AI settings use expanded dropdowns for provider, model, retries, thinking, and language. | Desktop layout and endpoint profile tests passed. |
| 2026-11-18 | W. API profile rows | Profile cards build the connection status once and share the default model label and action value. | Endpoint profile and AI cache tests passed. |
| 2026-11-18 | X. Backup status | Settings and the controller use `BackupPhase.isBusy`. | Backup archive and restore-path tests passed. |
| 2026-11-18 | Y. Adoption check | The bookshelf uses `ContentContainer` around its grid. | Bookshelf and reader checks passed. Across U–Y, 91 focused tests passed and Flutter analysis reported 8 existing informational findings outside the edited files. |
