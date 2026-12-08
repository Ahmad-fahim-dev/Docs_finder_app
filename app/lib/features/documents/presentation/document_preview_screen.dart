part of '../../../app.dart';

class DocumentPreviewScreen extends StatelessWidget {
  const DocumentPreviewScreen({super.key, required this.file});

  final DocumentModel file;

  Future<void> _openFile(BuildContext context) async {
    final result = await OpenFilex.open(file.path);
    if (!context.mounted || result.type == ResultType.done) return;
    _showMessage(context, 'Could not open document: ${result.message}');
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DocuMindColors.tintStrong,
      body: _mobileFrame(
        context,
        SafeArea(
          top: false,
          child: Column(
            children: [
              _GradientHeader(
                title: file.name,
                subtitle: 'On this device · ${_formatSize(file.size)}',
                onBack: () => Navigator.of(context).maybePop(),
                height: 132,
              ),
              Expanded(
                child: file.ext == 'pdf'
                    ? PdfViewer.file(file.path)
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: _SurfaceCard(
                          child: SelectableText(
                            file.bodyText.trim().isEmpty
                                ? 'No text could be extracted from this document.'
                                : file.bodyText,
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(height: 1.55),
                          ),
                        ),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: SafeArea(
                  top: false,
                  child: Semantics(
                    button: true,
                    label: 'Open in another app',
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _openFile(context),
                        icon: const Icon(Icons.open_in_new_rounded),
                        label: const Text('Open in another app'),
                        style: FilledButton.styleFrom(
                          backgroundColor: DocuMindColors.blackAction,
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
