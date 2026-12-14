import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../app/routes.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/library_design.dart';
import '../data/book_providers.dart';
import '../services/book_import_service.dart';
import 'book_actions.dart';

/// Reference books linked to a subject, on the subject page.
class SubjectBooksSection extends ConsumerWidget {
  const SubjectBooksSection({
    super.key,
    required this.subjectId,
    this.showCover = false,
  });

  final String subjectId;
  final bool showCover;

  Future<void> _linkExisting(
    BuildContext context,
    WidgetRef ref,
    List<ReferenceBook> linked,
  ) async {
    final all = await ref.read(bookRepositoryProvider).watchBooks().first;
    final candidates = [
      for (final b in all)
        if (!linked.any((l) => l.id == b.id)) b,
    ];
    if (!context.mounted) return;
    if (candidates.isEmpty) {
      await addBook(context, ref, subjectId: subjectId);
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Add a reference book'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, '__new__'),
            child: const ListTile(
              leading: Icon(Icons.upload_file),
              title: Text('Add a new PDF…'),
            ),
          ),
          for (final b in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, b.id),
              child: ListTile(
                leading: const Icon(Icons.menu_book),
                title: Text(b.title),
                subtitle: Text('${b.pageCount} pages · link to this subject'),
              ),
            ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == '__new__') {
      await addBook(context, ref, subjectId: subjectId);
    } else {
      await ref
          .read(bookRepositoryProvider)
          .setSubjectLinked(bookId: choice, subjectId: subjectId, linked: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final books =
        ref.watch(booksForSubjectProvider(subjectId)).valueOrNull ?? const [];
    void openBook(ReferenceBook book) => Navigator.of(
      context,
    ).pushNamed(AppRoutes.bookDetails, arguments: book.id);

    if (showCover) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LibraryHeading(
            books.length == 1 ? 'Reference Book' : 'Reference Books',
            size: 23,
            trailing: IconButton(
              tooltip: 'Add reference book',
              onPressed: () => _linkExisting(context, ref, books),
              icon: const Icon(Icons.add),
            ),
          ),
          if (books.isEmpty)
            OutlinedButton.icon(
              onPressed: () => _linkExisting(context, ref, books),
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Link a book'),
            )
          else ...[
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 270),
                child: _ReferenceCover(
                  key: ValueKey((books.first.id, books.first.storedFileName)),
                  book: books.first,
                  onOpen: () => openBook(books.first),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final book in books)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.menu_book_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: Text(
                  book.title,
                  style: librarySerif(16, weight: FontWeight.normal),
                ),
                subtitle: Text(
                  book.pageCount == 1 ? '1 page' : '${book.pageCount} pages',
                ),
                onTap: () => openBook(book),
              ),
          ],
        ],
      );
    }
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.menu_book, color: theme.colorScheme.primary),
            title: const Text('Reference books'),
            subtitle: Text(
              books.isEmpty
                  ? 'Read a textbook with AI and see which pages each lecture needs'
                  : '${books.length} book(s)',
            ),
            trailing: TextButton.icon(
              onPressed: () => _linkExisting(context, ref, books),
              icon: const Icon(Icons.add),
              label: const Text('Add'),
            ),
          ),
          for (final b in books)
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.only(left: 72, right: 16),
              title: Text(b.title),
              subtitle: Text('${b.pageCount} pages'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openBook(b),
            ),
        ],
      ),
    );
  }
}

class _ReferenceCover extends StatefulWidget {
  const _ReferenceCover({super.key, required this.book, required this.onOpen});

  final ReferenceBook book;
  final VoidCallback onOpen;

  @override
  State<_ReferenceCover> createState() => _ReferenceCoverState();
}

class _ReferenceCoverState extends State<_ReferenceCover> {
  late final _path = BookStorage.absolutePath(widget.book);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainer,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.smAll,
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onOpen,
        child: Semantics(
          label: 'Open ${widget.book.title}',
          child: AspectRatio(
            aspectRatio: 0.77,
            child: FutureBuilder<String>(
              future: _path,
              builder: (context, snapshot) {
                final path = snapshot.data;
                if (path == null) {
                  return snapshot.hasError
                      ? _fallback(colors)
                      : const Center(child: CircularProgressIndicator());
                }
                return PdfDocumentViewBuilder.file(
                  path,
                  builder: (context, document) =>
                      document == null || document.pages.isEmpty
                      ? _fallback(colors)
                      : PdfPageView(
                          document: document,
                          pageNumber: 1,
                          decoration: const BoxDecoration(color: Colors.white),
                        ),
                  loadingBuilder: (_) =>
                      const Center(child: CircularProgressIndicator()),
                  errorBuilder: (_, _, _) => _fallback(colors),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _fallback(ColorScheme colors) => Center(
    child: Icon(
      Icons.menu_book_outlined,
      size: 48,
      color: colors.onSurfaceVariant,
    ),
  );
}
