part of '../../../app.dart';

class SearchHomeScreen extends StatefulWidget {
  const SearchHomeScreen({super.key});

  @override
  State<SearchHomeScreen> createState() => _SearchHomeScreenState();
}

class _SearchHomeScreenState extends State<SearchHomeScreen> {
  final TextEditingController _searchController = TextEditingController(
    text: '',
  );
  int _selectedTab = 0;
  int _selectedMatchTab = 0;
  bool _showEmptyState = false;
  bool _isSearching = false;
  bool _isCheckingStorage = true;
  bool _needsPermission = false;
  bool _supportsAllFilesAccess = false;
  bool _hasAllFilesAccess = false;
  bool _isScanning = false;
  String? _startupError;
  SearchResult? _searchResult;
  ScanResult? _lastScanResult;
  final SearchService _searchService = SearchService();
  final FileIndexService _fileIndex = FileIndexService();
  final StoragePermissionService _permissionService =
      StoragePermissionService();
  final DocumentScannerService _scannerService = DocumentScannerService();

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndInitialize();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchService.dispose();
    super.dispose();
  }

  Future<void> _checkPermissionsAndInitialize() async {
    try {
      final hasFolder = await _permissionService.checkStoragePermission();
      final supportsAllFilesAccess = await _permissionService
          .supportsAllFilesAccess();
      final hasAllFilesAccess =
          supportsAllFilesAccess &&
          await _permissionService.checkAllFilesAccess();
      if (!mounted) return;
      setState(() {
        _supportsAllFilesAccess = supportsAllFilesAccess;
        _hasAllFilesAccess = hasAllFilesAccess;
        _needsPermission = !hasFolder && !hasAllFilesAccess;
      });

      if (hasFolder) {
        await _initializeIndex();
      }
    } on Object catch (error) {
      if (mounted) setState(() => _startupError = error.toString());
    } finally {
      if (mounted) setState(() => _isCheckingStorage = false);
    }
  }

  Future<void> _initializeIndex() async {
    final count = await _fileIndex.getFileCount();
    if (count == 0 && mounted) {
      await _startScan();
    }
  }

  Future<void> _requestPermissionAndScan() async {
    try {
      final granted = await _permissionService.requestStoragePermission();
      if (!mounted) return;
      if (!granted) {
        final hasFolder = await _permissionService.checkStoragePermission();
        if (mounted) setState(() => _needsPermission = !hasFolder);
        return;
      }
      setState(() => _needsPermission = false);
      await _startScan();
    } on Object catch (error) {
      if (mounted) _showMessage(context, 'Could not choose a folder: $error');
    }
  }

  Future<void> _requestAllFilesAccessAndScan() async {
    try {
      final granted =
          await _permissionService.checkAllFilesAccess() ||
          await _permissionService.requestAllFilesAccess();
      if (!mounted) return;
      if (!granted) {
        _showMessage(
          context,
          'Allow access to manage all files in Android Settings to scan storage.',
        );
        return;
      }
      setState(() {
        _hasAllFilesAccess = true;
        _needsPermission = false;
      });
      await _startAllStorageScan();
    } on Object catch (error) {
      if (mounted) {
        _showMessage(context, 'Could not get all-files access: $error');
      }
    }
  }

  Future<void> _startScan() async {
    await _runScan(allStorage: false);
  }

  Future<void> _startAllStorageScan() async {
    await _runScan(allStorage: true);
  }

  Future<void> _rescan() async {
    if (_hasAllFilesAccess) {
      await _requestAllFilesAccessAndScan();
    } else {
      await _startScan();
    }
  }

  Future<void> _runScan({required bool allStorage}) async {
    if (_isScanning) return;

    setState(() {
      _isScanning = true;
      _lastScanResult = null;
    });

    try {
      final result =
          await (allStorage
              ? _scannerService.scanAllStorage
              : _scannerService.scanSelectedFolder)(
            onProgress: (progress) {
              if (!mounted) return;
              setState(() {
                _lastScanResult = ScanResult(
                  totalFiles: progress.totalFiles,
                  indexedFiles: progress.indexedFiles,
                  errors: progress.errors,
                  errorMessages: progress.errorMessages,
                  warnings: progress.warnings,
                  warningCount: progress.warningCount,
                  duration: Duration.zero,
                  isWholeStorage: progress.isWholeStorage,
                );
              });
            },
          );

      if (mounted) {
        setState(() => _lastScanResult = result);
        _showMessage(context, _scanSummary(result));
      }
    } on Object catch (error) {
      if (mounted) {
        _showMessage(context, 'Scan failed: $error');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isScanning = false;
        });
      }
    }
  }

  void _selectSuggestion(String suggestion) {
    setState(() {
      _searchController.text = suggestion;
      _showEmptyState = false;
      _searchResult = null;
    });
  }

  Future<void> _submitSearch() async {
    FocusScope.of(context).unfocus();
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      _showMessage(context, 'Enter a search term to find local documents.');
      return;
    }

    setState(() {
      _isSearching = true;
      _showEmptyState = false;
      _selectedMatchTab = 0;
      _searchResult = null;
    });

    try {
      final result = await _searchService.search(query: query);
      if (!mounted) return;
      setState(() {
        _searchResult = result;
        _isSearching = false;
        _showEmptyState = result.rankedResults.isEmpty;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _showEmptyState = true;
      });
      _showMessage(context, 'Search failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_startupError != null) {
      return _StartupErrorScreen(
        message: 'Could not load local folder access: $_startupError',
        onRetry: () {
          setState(() {
            _startupError = null;
            _isCheckingStorage = true;
          });
          _checkPermissionsAndInitialize();
        },
      );
    }

    if (_isCheckingStorage) {
      return Scaffold(
        body: Center(
          child: Semantics(
            label: 'Loading document index',
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }

    // Show permission request screen if needed
    if (_needsPermission) {
      return Scaffold(
        backgroundColor: DocuMindColors.canvas,
        body: _mobileFrame(
          context,
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: DocuMindColors.tint,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(
                        Icons.folder_open_rounded,
                        color: DocuMindColors.primary,
                        size: 40,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      _supportsAllFilesAccess
                          ? 'Search your shared storage'
                          : 'Choose a folder to search',
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _supportsAllFilesAccess
                          ? 'Allow Android all-files access to scan supported '
                                "documents across shared storage. Other apps' "
                                'private data remains inaccessible. Or choose '
                                'one folder instead. This can take time; text stays on '
                                'this device.'
                          : 'Choose a folder containing your documents. DocFinder keeps access to it so you can search it again later.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    if (_supportsAllFilesAccess) ...[
                      _MotionActionButton(
                        onPressed: _requestAllFilesAccessAndScan,
                        child: const Text('Allow Access & Scan All Storage'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _requestPermissionAndScan,
                        icon: const Icon(Icons.folder_open_rounded),
                        label: const Text('Choose a Folder Instead'),
                      ),
                    ] else
                      _MotionActionButton(
                        onPressed: _requestPermissionAndScan,
                        child: const Text('Choose Folder & Scan'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      extendBody: true,
      body: _mobileFrame(
        context,
        Stack(
          children: [
            SafeArea(
              top: false,
              bottom: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  bottom: 124 + MediaQuery.paddingOf(context).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _HomeHeader(
                      onSettings: () =>
                          _openScreen(context, const FolderSettingsScreen()),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SearchPanel(
                              controller: _searchController,
                              onSubmit: _submitSearch,
                              onRescan: _rescan,
                              onSuggestion: _selectSuggestion,
                            ),
                            const SizedBox(height: 18),
                            _MatchTabs(
                              selectedIndex: _selectedMatchTab,
                              onSelected: (index) =>
                                  setState(() => _selectedMatchTab = index),
                            ),
                            const SizedBox(height: 12),
                            AnimatedSwitcher(
                              duration: MotionPrefs.duration(
                                context,
                                AppDurations.normal,
                              ),
                              switchInCurve: AppCurves.easeOutCubic,
                              switchOutCurve: AppCurves.easeInOutCubic,
                              child: _isSearching
                                  ? _LoadingState(
                                      key: const ValueKey('loading'),
                                    )
                                  : _showEmptyState
                                  ? _NoResultsState(
                                      key: const ValueKey('noSearchResults'),
                                      query: _searchController.text.trim(),
                                    )
                                  : _buildSearchResults(),
                            ),
                            const SizedBox(height: 22),
                            if (_isScanning || _lastScanResult != null) ...[
                              _ScanProgressCard(
                                isScanning: _isScanning,
                                scanResult: _lastScanResult,
                                onCancel: _scannerService.cancelScan,
                                onRetry: _rescan,
                              ),
                              const SizedBox(height: 16),
                            ],
                            _PhoneIndexCard(
                              onManage: () => _openScreen(
                                context,
                                const FolderSettingsScreen(),
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (_supportsAllFilesAccess) ...[
                              OutlinedButton.icon(
                                onPressed: _isScanning
                                    ? null
                                    : _requestAllFilesAccessAndScan,
                                icon: const Icon(Icons.storage_rounded),
                                label: Text(
                                  _hasAllFilesAccess
                                      ? 'Scan All Shared Storage'
                                      : 'Allow Access & Scan All Storage',
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            _StorageAccessCard(
                              key: const ValueKey('storageAccessCard'),
                              onTap: () => _openScreen(
                                context,
                                const FolderSettingsScreen(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 12 + MediaQuery.paddingOf(context).bottom,
              child: _BottomDock(
                selectedTab: _selectedTab,
                onSelect: (index) {
                  setState(() {
                    _selectedTab = index;
                    if (index == 0) _selectedMatchTab = 0;
                    if (index == 2) _selectedMatchTab = 2;
                  });
                  if (index == 1) {
                    _openScreen(context, const FolderSettingsScreen());
                  } else if (index == 3) {
                    _openScreen(context, const FolderSettingsScreen());
                  }
                },
                onAdd: _requestPermissionAndScan,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResults() {
    final result = _searchResult;
    if (result == null) return const SizedBox.shrink();

    return Column(
      key: ValueKey('search-results-$_selectedMatchTab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (result.warning != null) ...[
          Text(
            result.warning!,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 8),
        ],
        if (_selectedMatchTab != 1) ...[
          _AnswerCard(
            answer: _buildAnswerText(result),
            citations: _buildCitations(result),
            onFollowUp: () {
              setState(() {
                _selectedTab = 2;
                _selectedMatchTab = 2;
              });
            },
            onOpenFile: () {
              final topFile = result.rankedResults.isNotEmpty
                  ? result.rankedResults.first.file
                  : null;
              if (topFile != null) {
                _openScreen(
                  context,
                  DocumentPreviewScreen(file: topFile),
                  containerTransform: true,
                );
              }
            },
          ),
          const SizedBox(height: 16),
        ],
        if (_selectedMatchTab != 2) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Matches',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Text(
                '${result.rankedResults.length} files',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
          const SizedBox(height: 10),
          StaggeredList(children: _buildFileMatchTiles(result)),
        ],
        if (_selectedMatchTab == 2) ...[
          const SizedBox(height: 10),
          const _FollowUpCard(),
        ],
      ],
    );
  }

  String _buildAnswerText(SearchResult result) {
    final topResult = result.rankedResults.isNotEmpty
        ? result.rankedResults.first
        : null;
    if (topResult == null) return 'No answer found.';

    final text = topResult.file.snippet.trim();
    return text.isEmpty
        ? 'This document matched by its filename. Open the file to review it.'
        : text;
  }

  List<Widget> _buildCitations(SearchResult result) {
    return result.rankedResults.take(3).map((ranked) {
      return _CitationChip(
        fileName: ranked.file.name,
        page: 'Indexed text',
        onTap: () => _openScreen(
          context,
          DocumentPreviewScreen(file: ranked.file),
          containerTransform: true,
        ),
      );
    }).toList();
  }

  List<Widget> _buildFileMatchTiles(SearchResult result) {
    final tiles = <Widget>[];
    for (int i = 0; i < result.rankedResults.length; i++) {
      final ranked = result.rankedResults[i];
      final file = ranked.file;
      final iconData = _getFileIcon(file.extension);
      final iconColor = _getFileIconColor(file.extension);

      tiles.add(
        _FileMatchTile(
          key: ValueKey('result-${file.id}'),
          icon: iconData,
          iconColor: iconColor,
          title: file.name,
          subtitle: _formatFileSubtitle(file),
          onTap: () => _openScreen(
            context,
            DocumentPreviewScreen(file: file),
            containerTransform: true,
          ),
        ),
      );

      if (i < result.rankedResults.length - 1) {
        tiles.add(const SizedBox(height: 7));
      }
    }
    return tiles;
  }

  IconData _getFileIcon(String ext) {
    switch (ext.toLowerCase()) {
      case 'pdf':
        return Icons.picture_as_pdf_rounded;
      case 'docx':
      case 'doc':
        return Icons.description_rounded;
      case 'txt':
      case 'md':
        return Icons.article_rounded;
      case 'png':
      case 'jpg':
      case 'jpeg':
        return Icons.image_rounded;
      case 'xlsx':
      case 'csv':
        return Icons.table_chart_rounded;
      case 'pptx':
        return Icons.slideshow_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }

  Color _getFileIconColor(String ext) {
    switch (ext.toLowerCase()) {
      case 'pdf':
        return const Color(0xFFDF5D65);
      case 'docx':
      case 'doc':
        return const Color(0xFF4E78D6);
      case 'txt':
      case 'md':
        return const Color(0xFF15803D);
      case 'png':
      case 'jpg':
      case 'jpeg':
        return const Color(0xFFB45309);
      case 'xlsx':
      case 'csv':
        return const Color(0xFF0D9488);
      case 'pptx':
        return const Color(0xFF7C3AED);
      default:
        return DocuMindColors.muted;
    }
  }

  String _formatFileSubtitle(DocumentModel file) {
    final modifiedAt = file.modifiedAt;
    final modifiedDate =
        '${modifiedAt.year}-${modifiedAt.month.toString().padLeft(2, '0')}-${modifiedAt.day.toString().padLeft(2, '0')}';
    final size = _formatFileSize(file.size);
    return '$size · Updated $modifiedDate';
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: 'Searching your documents',
      child: _SurfaceCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Searching your documents...',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanProgressCard extends StatelessWidget {
  const _ScanProgressCard({
    required this.isScanning,
    required this.scanResult,
    required this.onCancel,
    required this.onRetry,
  });

  final bool isScanning;
  final ScanResult? scanResult;
  final VoidCallback onCancel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final progress = scanResult == null
        ? null
        : scanResult!.isWholeStorage
        ? (isScanning ? null : 1.0)
        : scanResult!.totalFiles > 0
        ? scanResult!.indexedFiles / scanResult!.totalFiles
        : 0.0;
    final statusText = isScanning
        ? (scanResult?.isWholeStorage == true
              ? 'Scanning Shared Storage'
              : 'Scanning Documents')
        : scanResult?.cancelled == true
        ? 'Scan Cancelled'
        : scanResult?.isWholeStorage == true
        ? 'Storage Scan Complete'
        : 'Scan Complete';

    return Semantics(
      liveRegion: true,
      label: statusText,
      child: _SurfaceCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: DocuMindColors.tint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.folder_open_rounded,
                    color: DocuMindColors.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isScanning
                            ? scanResult?.isWholeStorage == true
                                  ? 'Scanning Shared Storage...'
                                  : 'Scanning Documents...'
                            : scanResult?.cancelled == true
                            ? 'Scan Cancelled'
                            : scanResult?.isWholeStorage == true
                            ? 'Storage Scan Complete'
                            : 'Scan Complete',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(),
                      ),
                      if (scanResult != null)
                        Text(
                          scanResult!.isWholeStorage
                              ? '${scanResult!.totalFiles} supported files checked · '
                                    '${scanResult!.indexedFiles} indexed'
                              : '${scanResult!.indexedFiles} of '
                                    '${scanResult!.totalFiles} files indexed',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: DocuMindColors.muted),
                        ),
                    ],
                  ),
                ),
                if (isScanning)
                  IconButton(
                    onPressed: onCancel,
                    icon: const Icon(Icons.cancel_rounded),
                    tooltip: 'Cancel scan',
                  )
                else if (scanResult != null &&
                    (scanResult!.errors > 0 || scanResult!.cancelled))
                  TextButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: scanResult == null ? null : progress,
                minHeight: 6,
                backgroundColor: DocuMindColors.tint,
                color: DocuMindColors.primary,
              ),
            ),
            if (scanResult != null && scanResult!.errorMessages.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                '${scanResult!.errors} errors occurred',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: DocuMindColors.amber),
              ),
            ],
            if (scanResult != null && scanResult!.warningCount > 0) ...[
              const SizedBox(height: 8),
              Text(
                '${scanResult!.warningCount} files were indexed by name, but '
                'their text could not be extracted.',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: DocuMindColors.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CitationChip extends StatelessWidget {
  const _CitationChip({
    required this.fileName,
    required this.page,
    required this.onTap,
  });

  final String fileName;
  final String page;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Open citation $fileName',
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 270, minHeight: 48),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: DocuMindColors.tint,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: DocuMindColors.outline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.format_quote_rounded,
                  color: DocuMindColors.primary,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '$fileName · $page',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: DocuMindColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'Cited',
                  style: TextStyle(
                    color: DocuMindColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.onSettings});

  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 20;
    final headerHeight = largeText ? 220.0 : 174.0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(minHeight: headerHeight),
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF321476),
              DocuMindColors.heroStart,
              DocuMindColors.heroEnd,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(
                        color: DocuMindColors.blackAction,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.document_scanner_rounded,
                        color: Colors.white,
                        size: 19,
                      ),
                    ),
                    const Spacer(),
                    _HeroIconButton(
                      icon: Icons.notifications_none_rounded,
                      tooltip: 'Notifications',
                      onPressed: () => _showMessage(
                        context,
                        'Notifications are not available in this preview.',
                      ),
                    ),
                    const SizedBox(width: 8),
                    _HeroIconButton(
                      key: const ValueKey('settingsButton'),
                      icon: Icons.settings_outlined,
                      tooltip: 'Settings',
                      onPressed: onSettings,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (largeText)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Search a document',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(color: Colors.white, height: 1.15),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Search text in your selected folder',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: .9),
                          height: 1.35,
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Search a document',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(color: Colors.white, height: 1.15),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Search text in your selected folder',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: Colors.white.withValues(alpha: .9),
                                    height: 1.35,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const _MascotAvatar(size: 92),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GradientHeader extends StatelessWidget {
  const _GradientHeader({
    required this.title,
    required this.subtitle,
    required this.onBack,
    this.height = 164,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final double height;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final headerHeight = largeText ? height + 40 : height;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(minHeight: headerHeight),
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF321476),
              DocuMindColors.heroStart,
              DocuMindColors.heroEnd,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  onPressed: onBack,
                  tooltip: 'Back',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: .16),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(48, 48),
                    padding: EdgeInsets.zero,
                  ),
                  icon: const Icon(Icons.arrow_back_rounded, size: 19),
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  overflow: TextOverflow.visible,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(color: Colors.white, height: 1.15),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  overflow: TextOverflow.visible,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: .88),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchPanel extends StatelessWidget {
  const _SearchPanel({
    required this.controller,
    required this.onSubmit,
    required this.onRescan,
    required this.onSuggestion,
  });

  final TextEditingController controller;
  final VoidCallback onSubmit;
  final VoidCallback onRescan;
  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return _SurfaceCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final title = Expanded(
                child: Text(
                  'Search your on-device index',
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: DocuMindColors.ink),
                ),
              );
              final rescan = TextButton.icon(
                key: const ValueKey('rescanButton'),
                onPressed: onRescan,
                style: TextButton.styleFrom(
                  foregroundColor: DocuMindColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.sync_rounded, size: 14),
                label: const Text(
                  'Rescan',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              );
              if (largeText || constraints.maxWidth < 280) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Search your on-device index',
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: DocuMindColors.ink),
                    ),
                    Align(alignment: Alignment.centerRight, child: rescan),
                  ],
                );
              }
              return Row(children: [title, rescan]);
            },
          ),
          const SizedBox(height: 10),
          _SearchBox(controller: controller, onSubmit: onSubmit),
          const SizedBox(height: 9),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _SuggestionChip(
                  label: 'Lease deposit',
                  onTap: () => onSuggestion('rental lease deposit terms'),
                ),
                const SizedBox(width: 7),
                _SuggestionChip(
                  label: 'Tax 2025',
                  onTap: () => onSuggestion('2025 tax return summary'),
                ),
                const SizedBox(width: 7),
                _SuggestionChip(
                  label: 'Invoice',
                  onTap: () => onSuggestion('invoice payment due date'),
                ),
                const SizedBox(width: 7),
                _SuggestionChip(
                  label: 'Medical',
                  onTap: () => onSuggestion('medical report diagnosis'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchTabs extends StatelessWidget {
  const _MatchTabs({required this.selectedIndex, required this.onSelected});

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const _SectionTitle('Matches'),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFFEDE8F7),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              children: [
                _MatchTab(
                  label: 'Best match',
                  selected: selectedIndex == 0,
                  onTap: () => onSelected(0),
                ),
                _MatchTab(
                  label: 'Files',
                  selected: selectedIndex == 1,
                  onTap: () => onSelected(1),
                ),
                _MatchTab(
                  label: 'About',
                  selected: selectedIndex == 2,
                  onTap: () => onSelected(2),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MatchTab extends StatelessWidget {
  const _MatchTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        onTap: onTap,
        child: InkWell(
          onTap: () {
            if (!MotionPrefs.reduceMotion(context)) {
              HapticFeedback.selectionClick();
            }
            onTap();
          },
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              child: AnimatedContainer(
                duration: MotionPrefs.duration(context, AppDurations.fast),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                decoration: BoxDecoration(
                  color: selected ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: DocuMindColors.primary.withValues(
                              alpha: .08,
                            ),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected
                        ? DocuMindColors.primary
                        : DocuMindColors.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroIconButton extends StatelessWidget {
  const _HeroIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: .17),
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        padding: EdgeInsets.zero,
      ),
      icon: Icon(icon, size: 18),
    );
  }
}

class _MascotAvatar extends StatelessWidget {
  const _MascotAvatar({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFCFC8FF), Color(0xFFAAA0F4)],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: .42),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF21105E).withValues(alpha: .25),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: CustomPaint(painter: _MascotPainter(), size: Size.square(size)),
    );
  }
}

class _MascotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);

    final shadowPaint = Paint()
      ..color = const Color(0xFF4D3D9D).withValues(alpha: .18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(50, 80), width: 48, height: 11),
      shadowPaint,
    );

    final appendagePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFDFDFFF), Color(0xFF8F8CE0)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(const Rect.fromLTWH(15, 20, 70, 65));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(17, 36, 27, 55),
        const Radius.circular(7),
      ),
      appendagePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(73, 36, 83, 55),
        const Radius.circular(7),
      ),
      appendagePaint,
    );

    final bodyRect = const Rect.fromLTRB(28, 54, 72, 81);
    canvas.drawOval(
      bodyRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFE6E5FF), Color(0xFF9B98E9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(bodyRect),
    );

    final headRect = const Rect.fromLTRB(21, 19, 79, 68);
    canvas.drawRRect(
      RRect.fromRectAndRadius(headRect, const Radius.circular(23)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF0EFFF), Color(0xFFAAA8F1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(headRect),
    );

    final faceRect = const Rect.fromLTRB(29, 27, 71, 61);
    canvas.drawRRect(
      RRect.fromRectAndRadius(faceRect, const Radius.circular(16)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFFFEFF), Color(0xFFE5E1FF)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(faceRect),
    );

    final eyePaint = Paint()..color = const Color(0xFF34296D);
    canvas.drawCircle(const Offset(41, 43), 3.2, eyePaint);
    canvas.drawCircle(const Offset(59, 43), 3.2, eyePaint);
    final shinePaint = Paint()..color = Colors.white;
    canvas.drawCircle(const Offset(42, 42), 1.1, shinePaint);
    canvas.drawCircle(const Offset(60, 42), 1.1, shinePaint);

    final cheekPaint = Paint()
      ..color = const Color(0xFFFFB8CC).withValues(alpha: .7);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(34, 50), width: 7, height: 3.5),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(66, 50), width: 7, height: 3.5),
      cheekPaint,
    );

    final smilePaint = Paint()
      ..color = const Color(0xFF6D63B0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final smile = Path()
      ..moveTo(46, 51)
      ..quadraticBezierTo(50, 55, 54, 51);
    canvas.drawPath(smile, smilePaint);

    final footPaint = Paint()..color = const Color(0xFFB7B2EF);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(38, 78), width: 16, height: 7),
      footPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(62, 78), width: 16, height: 7),
      footPaint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SearchBox extends StatefulWidget {
  const _SearchBox({required this.controller, required this.onSubmit});

  final TextEditingController controller;
  final VoidCallback onSubmit;

  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  late final FocusNode _focusNode;
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode()..addListener(_handleFocusChanged);
    widget.controller.addListener(_handleTextChanged);
  }

  void _handleFocusChanged() {
    if (mounted) setState(() => _isFocused = _focusNode.hasFocus);
  }

  void _handleTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleTextChanged);
    _focusNode
      ..removeListener(_handleFocusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: MotionPrefs.duration(context, AppDurations.fast),
      curve: AppCurves.easeOutCubic,
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.only(left: 12, right: 5),
      decoration: BoxDecoration(
        color: _isFocused ? Colors.white : const Color(0xFFF7F3FF),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: _isFocused
              ? DocuMindColors.primary
              : DocuMindColors.primary.withValues(alpha: .18),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.auto_awesome_rounded,
            color: DocuMindColors.primary,
            size: 15,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Semantics(
              textField: true,
              label: 'Search documents',
              child: TextField(
                key: const ValueKey('searchInput'),
                controller: widget.controller,
                focusNode: _focusNode,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.search,
                textCapitalization: TextCapitalization.none,
                enableSuggestions: true,
                autocorrect: true,
                onSubmitted: (_) => widget.onSubmit(),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: DocuMindColors.ink),
                decoration: InputDecoration(
                  hintText: 'Search your documents',
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  suffixIcon: widget.controller.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            widget.controller.clear();
                            _focusNode.requestFocus();
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: DocuMindColors.muted,
                          ),
                        ),
                ),
              ),
            ),
          ),
          IconButton.filled(
            tooltip: 'Search files',
            onPressed: widget.onSubmit,
            style: IconButton.styleFrom(
              backgroundColor: DocuMindColors.blackAction,
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 48),
              padding: EdgeInsets.zero,
            ),
            icon: const Icon(Icons.arrow_upward_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: ActionChip(
        onPressed: onTap,
        label: Text(label),
        labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: DocuMindColors.primary,
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: DocuMindColors.tint,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        visualDensity: VisualDensity.standard,
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(title, style: Theme.of(context).textTheme.titleMedium);
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    required this.answer,
    required this.citations,
    required this.onFollowUp,
    required this.onOpenFile,
  });

  final String answer;
  final List<Widget> citations;
  final VoidCallback onFollowUp;
  final VoidCallback onOpenFile;

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 27,
                height: 27,
                decoration: BoxDecoration(
                  color: DocuMindColors.tint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: DocuMindColors.primary,
                  size: 15,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Best match',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${citations.length} matching document${citations.length == 1 ? '' : 's'}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              _StatusPill(
                label: citations.isEmpty ? 'No match' : 'Local match',
                color: DocuMindColors.primary,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            answer,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(height: 1.35),
          ),
          const SizedBox(height: 8),
          if (citations.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 8, children: citations),
          const SizedBox(height: 9),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: onFollowUp,
                style: FilledButton.styleFrom(
                  foregroundColor: DocuMindColors.primary,
                  backgroundColor: DocuMindColors.tint,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  minimumSize: const Size(0, 48),
                ),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 14),
                label: const Text('About local search'),
              ),
              FilledButton.icon(
                onPressed: onOpenFile,
                style: FilledButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: DocuMindColors.blackAction,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  minimumSize: const Size(0, 48),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 14),
                label: const Text('Open file'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoResultsState extends StatelessWidget {
  const _NoResultsState({super.key, required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      child: _SurfaceCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: DocuMindColors.tint,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.search_off_rounded,
                color: DocuMindColors.primary,
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'No matching documents',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 7),
            Text(
              'No documents matched “$query”. Try different words or check whether your folder has been indexed.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _FileMatchTile extends StatelessWidget {
  const _FileMatchTile({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final titleText = Text(
      title,
      style: Theme.of(context).textTheme.titleMedium,
    );
    return Semantics(
      button: true,
      label: '$title. $subtitle',
      onTap: onTap,
      child: PressableScale(
        onTap: onTap,
        child: _SurfaceCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 15,
              vertical: 6,
            ),
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: iconColor),
            ),
            title: titleText,
            subtitle: Text(
              subtitle,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: DocuMindColors.muted,
              size: 19,
            ),
          ),
        ),
      ),
    );
  }
}

class _FollowUpCard extends StatelessWidget {
  const _FollowUpCard();

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Local document search',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 8),
          Text(
            'Results are ranked from text stored on this device. DocFinder does not generate answers or send your documents to a server.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _PhoneIndexCard extends StatelessWidget {
  const _PhoneIndexCard({required this.onManage});

  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final manageAction = TextButton(
      onPressed: onManage,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        minimumSize: const Size(48, 48),
      ),
      child: const Text('Manage folder  ›'),
    );
    final title = Text(
      'Local index',
      style: Theme.of(context).textTheme.titleMedium,
    );
    return _SurfaceCard(
      padding: const EdgeInsets.all(17),
      child: Column(
        children: [
          if (largeText) ...[
            Row(
              children: [
                const Icon(
                  Icons.folder_copy_outlined,
                  color: DocuMindColors.primary,
                ),
                const SizedBox(width: 9),
                Expanded(child: title),
              ],
            ),
            Align(alignment: Alignment.centerRight, child: manageAction),
          ] else
            Row(
              children: [
                const Icon(
                  Icons.folder_copy_outlined,
                  color: DocuMindColors.primary,
                ),
                const SizedBox(width: 9),
                Expanded(child: title),
                manageAction,
              ],
            ),
          const Divider(height: 20),
          Text(
            'Documents from your selected folder stay on this device.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _StorageAccessCard extends StatelessWidget {
  const _StorageAccessCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 3),
        leading: const CircleAvatar(
          backgroundColor: DocuMindColors.tint,
          child: Icon(Icons.folder_open_rounded, color: DocuMindColors.primary),
        ),
        title: Text(
          'Manage selected folder',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontSize: 14),
        ),
        subtitle: Text(
          'Change folder access or rescan your local index.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

class _BottomDock extends StatelessWidget {
  const _BottomDock({
    required this.selectedTab,
    required this.onSelect,
    required this.onAdd,
  });

  final int selectedTab;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final children = [
      _DockItem(
        icon: Icons.home_rounded,
        label: 'Home',
        selected: selectedTab == 0,
        onTap: () => onSelect(0),
      ),
      _DockItem(
        icon: Icons.folder_outlined,
        label: 'Files',
        selected: selectedTab == 1,
        onTap: () => onSelect(1),
      ),
      IconButton.filled(
        onPressed: onAdd,
        tooltip: 'Choose folder',
        style: IconButton.styleFrom(
          backgroundColor: DocuMindColors.blackAction,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
        ),
        icon: const Icon(Icons.add_rounded, size: 25),
      ),
      _DockItem(
        icon: Icons.chat_bubble_outline_rounded,
        label: 'About',
        selected: selectedTab == 2,
        onTap: () => onSelect(2),
      ),
      _DockItem(
        icon: Icons.settings_outlined,
        label: 'Settings',
        selected: selectedTab == 3,
        onTap: () => onSelect(3),
      ),
    ];
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF392B74).withValues(alpha: .16),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: largeText
          ? Wrap(
              alignment: WrapAlignment.spaceAround,
              spacing: 4,
              runSpacing: 4,
              children: children,
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: children,
            ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? DocuMindColors.primary : DocuMindColors.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: InkWell(
        onTap: () {
          if (!MotionPrefs.reduceMotion(context)) {
            HapticFeedback.selectionClick();
          }
          onTap();
        },
        borderRadius: BorderRadius.circular(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: MotionPrefs.duration(context, AppDurations.fast),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(scale: animation, child: child),
                  ),
                  child: Icon(
                    icon,
                    key: ValueKey('$label-$selected'),
                    size: 19,
                    color: color,
                  ),
                ),
                const SizedBox(height: 3),
                AnimatedDefaultTextStyle(
                  duration: MotionPrefs.duration(context, AppDurations.fast),
                  curve: AppCurves.easeOutCubic,
                  style:
                      Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: color,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ) ??
                      TextStyle(
                        color: color,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                  child: Text(label),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
