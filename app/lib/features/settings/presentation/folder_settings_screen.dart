part of '../../../app.dart';

class FolderSettingsScreen extends StatefulWidget {
  const FolderSettingsScreen({super.key});

  @override
  State<FolderSettingsScreen> createState() => _FolderSettingsScreenState();
}

class _FolderSettingsScreenState extends State<FolderSettingsScreen> {
  final StoragePermissionService _storage = StoragePermissionService();
  final DocumentScannerService _scanner = DocumentScannerService();
  final FileIndexService _fileIndex = FileIndexService();
  Future<String?> _folderName = Future.value();
  Future<int> _documentCount = Future.value(0);
  Future<bool> _allFilesSupported = Future.value(false);
  Future<bool> _allFilesAccess = Future.value(false);
  ScanProgress? _scanProgress;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    _folderName = _storage.getSelectedFolderName();
    _documentCount = _fileIndex.getFileCount();
    _allFilesSupported = _storage.supportsAllFilesAccess();
    _allFilesAccess = _storage.checkAllFilesAccess();
  }

  Future<void> _selectFolder() async {
    setState(() => _isBusy = true);
    try {
      final selected = await _storage.requestStoragePermission();
      if (!selected) return;
      final result = await _scanner.scanSelectedFolder();
      if (!mounted) return;
      setState(_refresh);
      _showMessage(context, _scanSummary(result));
    } on Object catch (error) {
      if (mounted) _showMessage(context, 'Could not index folder: $error');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _rescan() async {
    setState(() => _isBusy = true);
    try {
      if (await _storage.getSelectedFolderName() == null) {
        throw StateError('Choose a folder before rescanning.');
      }
      final result = await _scanner.scanSelectedFolder();
      if (!mounted) return;
      setState(_refresh);
      _showMessage(context, _scanSummary(result));
    } on Object catch (error) {
      if (mounted) _showMessage(context, 'Could not scan folder: $error');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _scanAllStorage() async {
    setState(() {
      _isBusy = true;
      _scanProgress = null;
    });
    try {
      if (!await _storage.supportsAllFilesAccess()) {
        throw UnsupportedError(
          'Whole-storage scanning requires Android 11 or later.',
        );
      }
      final granted =
          await _storage.checkAllFilesAccess() ||
          await _storage.requestAllFilesAccess();
      if (!granted) {
        if (mounted) {
          _showMessage(
            context,
            'Allow access to manage all files in Android Settings to scan storage.',
          );
        }
        return;
      }
      if (mounted) {
        setState(_refresh);
      }
      final result = await _scanner.scanAllStorage(
        onProgress: (progress) {
          if (mounted) {
            setState(() => _scanProgress = progress);
          }
        },
      );
      if (!mounted) return;
      setState(_refresh);
      _showMessage(context, _scanSummary(result));
    } on Object catch (error) {
      if (mounted) {
        _showMessage(context, 'Could not scan shared storage: $error');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _scanProgress = null;
        });
      }
    }
  }

  Future<void> _clearIndex() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear local index?'),
        content: const Text(
          'This removes indexed text and app-private imported copies. '
          'Original files remain in your folders.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      await _scanner.clearIndex();
      if (!mounted) return;
      setState(_refresh);
      _showMessage(context, 'Local index and private copies cleared.');
    } on Object catch (error) {
      if (mounted) _showMessage(context, 'Could not clear index: $error');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SubpageScaffold(
      title: 'Folders & Index',
      subtitle: 'Manage your on-device document search.',
      onBack: () => Navigator.of(context).maybePop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          _SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Selected folder',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                FutureBuilder<String?>(
                  future: _folderName,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Text(
                        'Could not read selected folder: ${snapshot.error}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      );
                    }
                    return Text(
                      snapshot.data ?? 'No folder selected',
                      style: Theme.of(context).textTheme.bodyMedium,
                    );
                  },
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _isBusy ? null : _selectFolder,
                  icon: const Icon(Icons.folder_open_rounded),
                  label: const Text('Choose another folder'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FutureBuilder<bool>(
            future: _allFilesSupported,
            builder: (context, supportSnapshot) {
              if (supportSnapshot.hasError) {
                return Text(
                  'Could not check Android storage support: '
                  '${supportSnapshot.error}',
                );
              }
              if (supportSnapshot.data != true) {
                return const SizedBox.shrink();
              }
              return _SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Whole shared storage',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Scan supported documents across readable shared-storage '
                      'volumes. There is no overall file or size cap, so a scan '
                      'can take time and use app database space. Documents are '
                      'indexed in place; original files stay where they are. '
                      "Android does not expose other apps' private data.",
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 8),
                    FutureBuilder<bool>(
                      future: _allFilesAccess,
                      builder: (context, accessSnapshot) {
                        if (accessSnapshot.hasError) {
                          return Text(
                            'Could not check all-files access: '
                            '${accessSnapshot.error}',
                          );
                        }
                        return Text(
                          accessSnapshot.data == true
                              ? 'All-files access is enabled.'
                              : 'Android Settings approval is required.',
                          style: Theme.of(context).textTheme.bodySmall,
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _isBusy ? null : _scanAllStorage,
                      icon: Icon(
                        _isBusy
                            ? Icons.hourglass_top_rounded
                            : Icons.storage_rounded,
                      ),
                      label: Text(
                        _isBusy
                            ? 'Scanning Shared Storage...'
                            : 'Scan All Shared Storage',
                      ),
                    ),
                    if (_scanProgress != null) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(),
                      const SizedBox(height: 6),
                      Text(
                        '${_scanProgress!.totalFiles} supported files checked · '
                        '${_scanProgress!.indexedFiles} indexed',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _scanner.cancelScan,
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('Cancel scan'),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          _SurfaceCard(
            child: Builder(
              builder: (context) {
                final largeText =
                    MediaQuery.textScalerOf(context).scale(1) > 1.3;
                final countText = FutureBuilder<int>(
                  future: _documentCount,
                  builder: (context, snapshot) => Text(
                    snapshot.hasError
                        ? 'Could not load the local index'
                        : '${snapshot.data ?? 0} documents indexed',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                );
                final rescanAction = TextButton.icon(
                  onPressed: _isBusy ? null : _rescan,
                  icon: const Icon(Icons.sync_rounded, size: 17),
                  label: const Text('Rescan'),
                );
                if (largeText) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.storage_rounded,
                            color: DocuMindColors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: countText),
                        ],
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: rescanAction,
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    const Icon(
                      Icons.storage_rounded,
                      color: DocuMindColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: countText),
                    rescanAction,
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _isBusy ? null : _clearIndex,
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Clear Local Index & Imported Copies'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
              minimumSize: const Size.fromHeight(48),
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Scans add to the on-device index. Clearing it removes app-private '
            'copies from folder imports, not original shared-storage files. '
            'Folder and all-files access can be revoked in Android Settings.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
