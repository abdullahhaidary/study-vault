import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/library_design.dart';
import '../../data/materials_providers.dart';

/// Inline desktop preview. The full reader still owns annotations and saved
/// reading positions.
class LessonPdfPreview extends StatefulWidget {
  const LessonPdfPreview({
    super.key,
    required this.material,
    required this.onOpen,
    required this.onDownload,
  });

  final LessonMaterial material;
  final ValueChanged<int?> onOpen;
  final VoidCallback onDownload;

  static double heightOf(BuildContext context) =>
      (MediaQuery.sizeOf(context).height - 206).clamp(420.0, 790.0);

  @override
  State<LessonPdfPreview> createState() => _LessonPdfPreviewState();
}

class _LessonPdfPreviewState extends State<LessonPdfPreview> {
  late final _path = materialAbsolutePath(widget.material);
  final _viewer = PdfViewerController();
  int _pageCount = 0;
  int _page = 1;

  void _open() => widget.onOpen(_pageCount == 0 ? null : _page);

  void _goTo(int page) {
    if (!_viewer.isReady || page < 1 || page > _pageCount) return;
    _viewer.goToPage(pageNumber: page);
  }

  Future<void> _pickPage() async {
    final page = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Go to page'),
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          textInputAction: TextInputAction.go,
          decoration: InputDecoration(hintText: '1–$_pageCount'),
          onSubmitted: (value) {
            final page = int.tryParse(value);
            if (page != null && page >= 1 && page <= _pageCount) {
              Navigator.pop(context, page);
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (mounted && page != null) _goTo(page);
  }

  Widget _toolbar(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 585;
        return Padding(
          padding: const EdgeInsets.all(6),
          child: Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: _open,
                  style: TextButton.styleFrom(
                    alignment: AlignmentDirectional.centerStart,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    textStyle: librarySerif(15, weight: FontWeight.normal),
                  ),
                  icon: const Icon(Icons.description_outlined, size: 21),
                  label: Text(
                    widget.material.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Previous page',
                onPressed: _page > 1 ? () => _goTo(_page - 1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              TextButton(
                onPressed: _pageCount > 0 ? _pickPage : null,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  minimumSize: const Size(30, 40),
                ),
                child: Text(_pageCount > 0 ? '$_page / $_pageCount' : '–'),
              ),
              IconButton(
                tooltip: 'Next page',
                onPressed: _page < _pageCount ? () => _goTo(_page + 1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
              if (wide) ...[
                IconButton(
                  tooltip: 'Zoom out',
                  onPressed: _pageCount > 0 ? () => _viewer.zoomDown() : null,
                  icon: const Icon(Icons.remove),
                ),
                ListenableBuilder(
                  listenable: _viewer,
                  builder: (context, _) => Text(
                    _viewer.isReady
                        ? '${(_viewer.currentZoom * 100).round()}%'
                        : '–',
                  ),
                ),
                IconButton(
                  tooltip: 'Zoom in',
                  onPressed: _pageCount > 0 ? () => _viewer.zoomUp() : null,
                  icon: const Icon(Icons.add),
                ),
                IconButton(
                  tooltip: 'Download PDF',
                  onPressed: widget.onDownload,
                  icon: const Icon(Icons.download_outlined),
                ),
              ] else
                PopupMenuButton<String>(
                  tooltip: 'PDF options',
                  onSelected: (action) {
                    switch (action) {
                      case 'out':
                        _viewer.zoomDown();
                      case 'in':
                        _viewer.zoomUp();
                      case 'download':
                        widget.onDownload();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'out',
                      enabled: _pageCount > 0,
                      child: const Text('Zoom out'),
                    ),
                    PopupMenuItem(
                      value: 'in',
                      enabled: _pageCount > 0,
                      child: const Text('Zoom in'),
                    ),
                    const PopupMenuItem(
                      value: 'download',
                      child: Text('Download PDF'),
                    ),
                  ],
                ),
              IconButton(
                tooltip: 'Open full reader',
                onPressed: _open,
                icon: const Icon(Icons.open_in_full),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: SizedBox(
        height: LessonPdfPreview.heightOf(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _toolbar(context),
            const Divider(),
            Expanded(
              child: FutureBuilder<String>(
                future: _path,
                builder: (context, snapshot) {
                  final path = snapshot.data;
                  if (path == null) {
                    return snapshot.hasError
                        ? _unavailable()
                        : const Center(child: CircularProgressIndicator());
                  }
                  return PdfViewer.file(
                    path,
                    controller: _viewer,
                    params: PdfViewerParams(
                      backgroundColor: colors.surfaceContainerHighest,
                      margin: AppSpacing.sm,
                      pageDropShadow: const BoxShadow(
                        blurRadius: 5,
                        color: Colors.black26,
                      ),
                      errorBannerBuilder: (_, _, _, _) => _unavailable(),
                      onViewerReady: (pdf, viewer) {
                        if (mounted) {
                          setState(() => _pageCount = pdf.pages.length);
                        }
                      },
                      onPageChanged: (page) {
                        if (mounted && page != null && page != _page) {
                          setState(() => _page = page);
                        }
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _unavailable() => Center(
    child: TextButton.icon(
      onPressed: _open,
      icon: const Icon(Icons.open_in_new),
      label: const Text('Preview unavailable. Open PDF'),
    ),
  );
}
