import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:academia_sync/features/ai/ai_providers.dart';
import 'package:academia_sync/features/ai/models/ai_models.dart';
import 'package:academia_sync/features/ai/presentation/page_summary_sheet.dart';

// @screen Viewer: ViewerScreen widget
class ViewerScreen extends ConsumerStatefulWidget {
  final String fileUrl;
  final String title;
  final String? resourceType;
  final String? courseCode;
  final int? resourceId;
  final int? initialPage;
  final Dio? dio;

  const ViewerScreen({
    super.key,
    required this.fileUrl,
    required this.title,
    this.resourceType,
    this.courseCode,
    this.resourceId,
    this.initialPage,
    this.dio,
  });

  @override
  ConsumerState<ViewerScreen> createState() => _ViewerScreenState();
}

class _ViewerScreenState extends ConsumerState<ViewerScreen> {
  late PdfViewerController _pdfViewerController;
  final TextEditingController _pageController = TextEditingController();
  final TransformationController _imageTransformController = TransformationController();
  final CancelToken _cancelToken = CancelToken();
  Dio? _ownedDio;

  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  int _pageNumber = 1;
  String _selectedText = '';
  int _totalPages = 0;
  bool _isPresentationMode = false;

  // Text file content
  String? _textContent;
  double _textFontSize = 14.0;

  // Real file size metadata from HTTP HEAD (for binary Office docs)
  String? _officeFileSizeLabel;

  Dio _getDio() {
    if (widget.dio != null) return widget.dio!;
    _ownedDio ??= Dio();
    return _ownedDio!;
  }

  @override
  void initState() {
    super.initState();
    _pdfViewerController = PdfViewerController();

    if (_isTextFile(widget.fileUrl)) {
      _loadTextFile();
    } else {
      _isLoading = false;
      if (_isWord(widget.fileUrl) || _isPpt(widget.fileUrl) || _isExcel(widget.fileUrl)) {
        _probeOfficeFileMetadata();
      }
    }
  }

  Future<void> _probeOfficeFileMetadata() async {
    try {
      final res = await _getDio().head<dynamic>(widget.fileUrl, cancelToken: _cancelToken);
      final lenHeader = res.headers.value('content-length');
      final bytes = int.tryParse(lenHeader ?? '');
      if (bytes != null && bytes > 0 && mounted) {
        final kb = bytes / 1024;
        setState(() {
          _officeFileSizeLabel = kb >= 1024
              ? '${(kb / 1024).toStringAsFixed(2)} MB'
              : '${kb.toStringAsFixed(1)} KB';
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _cancelToken.cancel();
    _ownedDio?.close(force: true);
    _pdfViewerController.dispose();
    _pageController.dispose();
    _imageTransformController.dispose();
    super.dispose();
  }

  String _getFileExtension(String url) {
    try {
      final uri = Uri.parse(url);
      final path = uri.path;
      if (path.contains('.')) {
        return path.split('.').last.toLowerCase();
      }
    } catch (_) {}
    return '';
  }

  bool _isPdf(String url) {
    final ext = _getFileExtension(url);
    return ext == 'pdf' || url.toLowerCase().contains('/pdf');
  }

  bool _isImage(String url) {
    final ext = _getFileExtension(url);
    return ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'svg'].contains(ext);
  }

  bool _isTextFile(String url) {
    final ext = _getFileExtension(url);
    return ['txt', 'csv', 'log', 'json', 'md', 'rtf', 'py', 'dart', 'java', 'html', 'css'].contains(ext);
  }

  bool _isWord(String url) {
    final ext = _getFileExtension(url);
    return ['doc', 'docx', 'odt'].contains(ext);
  }

  bool _isPpt(String url) {
    final ext = _getFileExtension(url);
    return ['ppt', 'pptx'].contains(ext);
  }

  bool _isExcel(String url) {
    final ext = _getFileExtension(url);
    return ['xls', 'xlsx'].contains(ext);
  }

  Future<void> _loadTextFile() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      // @api Viewer: backend API request
      final res = await _getDio().get<dynamic>(
        widget.fileUrl,
        cancelToken: _cancelToken,
        options: Options(responseType: ResponseType.plain),
      );
      if (mounted) {
        setState(() {
          _textContent = res.data?.toString() ?? 'Empty file content.';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _textContent = 'Could not load raw text stream directly.\nURL: ${widget.fileUrl}\n\nYou can view and download the original file using the action buttons above.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _launchExternalUrl() async {
    final uri = Uri.tryParse(widget.fileUrl);
    if (uri != null) {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not launch URL: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isPdfFile = _isPdf(widget.fileUrl);
    final isImg = _isImage(widget.fileUrl);
    final isTxt = _isTextFile(widget.fileUrl);
    final isDoc = _isWord(widget.fileUrl);
    final isPres = _isPpt(widget.fileUrl);
    final isSpreadsheet = _isExcel(widget.fileUrl);

    String typeBadge = 'DOCUMENT';
    // @color Viewer: UI color styling
    Color badgeColor = const Color(0xFFD46849);
    if (isPdfFile) {
      typeBadge = 'PDF';
      // @color Viewer: UI color styling
      badgeColor = Colors.red.shade700;
    } else if (isImg) {
      typeBadge = 'IMAGE';
      // @color Viewer: UI color styling
      badgeColor = Colors.teal;
    } else if (isDoc) {
      typeBadge = 'WORD DOC';
      // @color Viewer: UI color styling
      badgeColor = Colors.blue.shade700;
    } else if (isPres) {
      typeBadge = 'SLIDES / PPT';
      // @color Viewer: UI color styling
      badgeColor = Colors.orange.shade800;
    } else if (isSpreadsheet) {
      typeBadge = 'EXCEL';
      // @color Viewer: UI color styling
      badgeColor = Colors.green.shade700;
    } else if (isTxt) {
      typeBadge = 'TEXT';
      // @color Viewer: UI color styling
      badgeColor = Colors.blueGrey;
    }

    return Scaffold(
      // @color Viewer: UI color styling
      backgroundColor: isDark ? const Color(0xFF141922) : const Color(0xFFFBF6EE),
      appBar: _isPresentationMode
          ? null
          : AppBar(
              // @color Viewer: UI color styling
              backgroundColor: isDark ? const Color(0xFF1E2633) : Colors.white,
              elevation: 0.5,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  if (widget.courseCode != null && widget.courseCode!.isNotEmpty)
                    Text(
                      widget.courseCode!,
                      // @color Viewer: UI color styling
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                    ),
                ],
              ),
              actions: [
                // Format Badge
                Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      typeBadge,
                      style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),

                // PDF specific controls
                if (isPdfFile && !_isLoading && !_hasError && _totalPages > 0) ...[
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6.0),
                      child: Text(
                        '$_pageNumber/$_totalPages',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(_isPresentationMode ? Icons.fullscreen_exit : Icons.fullscreen),
                    tooltip: 'Fullscreen Mode',
                    // @button Viewer: user tap action
                    onPressed: () => setState(() => _isPresentationMode = !_isPresentationMode),
                  ),
                ],

                // Image specific reset zoom
                if (isImg)
                  IconButton(
                    icon: const Icon(Icons.zoom_out_map),
                    tooltip: 'Reset Zoom',
                    // @button Viewer: user tap action
                    onPressed: () {
                      _imageTransformController.value = Matrix4.identity();
                    },
                  ),

                // Explain at my level
                IconButton(
                  icon: const Icon(Icons.psychology_alt_outlined),
                  // @color Viewer: UI color styling
                  color: const Color(0xFFD97757),
                  tooltip: 'Explain at my level',
                  // @button Viewer: user tap action
                  onPressed: _explainCurrentPage,
                ),
                // AI Page / Document Summary
                IconButton(
                  icon: const Icon(Icons.auto_awesome_rounded),
                  // @color Viewer: UI color styling
                  color: const Color(0xFFD97757),
                  tooltip: 'AI Summarize Page',
                  // @button Viewer: user tap action
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      // @color Viewer: UI color styling
                      backgroundColor: Colors.transparent,
                      builder: (_) => PageSummarySheet(
                        resourceId: widget.resourceId,
                        title: widget.title,
                        courseCode: widget.courseCode ?? 'COURSE',
                        initialPage: _pageNumber > 0 ? _pageNumber : 1,
                        totalPagesHint: _totalPages > 0 ? _totalPages : 1,
                        inlineTextFallback: _textContent,
                      ),
                    );
                  },
                ),

                // Open external / Download
                IconButton(
                  icon: const Icon(Icons.open_in_new_rounded),
                  tooltip: 'Open in Browser / External App',
                  // @button Viewer: user tap action
                  onPressed: _launchExternalUrl,
                ),
                const SizedBox(width: 4),
              ],
            ),
      body: SafeArea(
        child: Stack(
          children: [
            // 1. PDF VIEWER
            if (isPdfFile)
              SfPdfViewer.network(
                widget.fileUrl,
                controller: _pdfViewerController,
                onDocumentLoaded: (PdfDocumentLoadedDetails details) {
                  if (!mounted) return;
                  setState(() {
                    _isLoading = false;
                    _totalPages = details.document.pages.count;
                  });
                  if (widget.initialPage != null &&
                      widget.initialPage! > 1 &&
                      widget.initialPage! <= details.document.pages.count) {
                    _pdfViewerController.jumpToPage(widget.initialPage!);
                  }
                },
                onTextSelectionChanged: (PdfTextSelectionChangedDetails details) {
                  if (!mounted) return;
                  setState(() {
                    _selectedText = details.selectedText?.trim() ?? '';
                  });
                },
                onPageChanged: (PdfPageChangedDetails details) {
                  if (!mounted) return;
                  setState(() {
                    _pageNumber = details.newPageNumber;
                    _pageController.text = _pageNumber.toString();
                  });
                },
                onDocumentLoadFailed: (PdfDocumentLoadFailedDetails details) {
                  if (!mounted) return;
                  setState(() {
                    _isLoading = false;
                    _hasError = true;
                    _errorMessage = details.description;
                  });
                },
              )

            // 2. IMAGE VIEWER
            else if (isImg)
              InteractiveViewer(
                transformationController: _imageTransformController,
                minScale: 0.5,
                maxScale: 6.0,
                child: Center(
                  child: Image.network(
                    widget.fileUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Center(
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded / loadingProgress.expectedTotalBytes!
                              : null,
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // @color Viewer: UI color styling
                            const Icon(Icons.image_not_supported_outlined, size: 54, color: Colors.orange),
                            const SizedBox(height: 12),
                            const Text('Image preview could not be loaded.', style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            ElevatedButton.icon(
                              // @button Viewer: user tap action
                              onPressed: _launchExternalUrl,
                              icon: const Icon(Icons.download_rounded),
                              label: const Text('Open / Download Image'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              )

            // 3. TEXT / CODE / CSV VIEWER
            else if (isTxt)
              _buildTextViewer(isDark)

            // 4. WORD DOCUMENT (.doc, .docx) INTERNAL VIEWER
            else if (isDoc)
              _buildWordDocViewer(isDark)

            // 5. POWERPOINT PRESENTATION (.ppt, .pptx) VIEWER
            else if (isPres)
              _buildPresentationViewer(isDark)

            // 6. SPREADSHEET (.xls, .xlsx) VIEWER
            else if (isSpreadsheet)
              _buildSpreadsheetViewer(isDark)

            // 7. GENERIC DOCUMENT VIEWER
            else
              _buildGenericDocumentViewer(isDark),

            // Loading overlay
            if (_isLoading)
              Container(
                // @color Viewer: UI color styling
                color: isDark ? Colors.black54 : Colors.white60,
                child: const Center(
                  child: CircularProgressIndicator(),
                ),
              ),

            // Error Overlay
            if (_hasError)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // @color Viewer: UI color styling
                      const Icon(Icons.warning_amber_rounded, size: 58, color: Colors.orange),
                      const SizedBox(height: 14),
                      const Text(
                        'Unable to render document internally',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _errorMessage.isNotEmpty ? _errorMessage : 'Document stream failed to load.',
                        textAlign: TextAlign.center,
                        // @color Viewer: UI color styling
                        style: const TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        // @button Viewer: user tap action
                        onPressed: _launchExternalUrl,
                        icon: const Icon(Icons.open_in_new_rounded),
                        label: const Text('Open External Viewer'),
                      ),
                    ],
                  ),
                ),
              ),

            // Presentation Mode exit button overlay
            if (_isPresentationMode)
              Positioned(
                top: 16,
                right: 16,
                child: Material(
                  // @color Viewer: UI color styling
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                  child: IconButton(
                    // @color Viewer: UI color styling
                    icon: const Icon(Icons.fullscreen_exit, color: Colors.white),
                    tooltip: 'Exit Fullscreen',
                    // @button Viewer: user tap action
                    onPressed: () => setState(() => _isPresentationMode = false),
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: (isPdfFile && !_isLoading && !_hasError && !_isPresentationMode && _totalPages > 0)
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              // @color Viewer: UI color styling
              color: isDark ? const Color(0xFF1E2633) : Colors.white,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.first_page),
                    // @button Viewer: user tap action
                    onPressed: () => _pdfViewerController.firstPage(),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    // @button Viewer: user tap action
                    onPressed: () => _pdfViewerController.previousPage(),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 55,
                    child: TextField(
                      controller: _pageController,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 8),
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (value) {
                        final page = int.tryParse(value);
                        if (page != null && page >= 1 && page <= _totalPages) {
                          _pdfViewerController.jumpToPage(page);
                        } else {
                          _pageController.text = _pageNumber.toString();
                        }
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                    child: Text('of $_totalPages'),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    // @button Viewer: user tap action
                    onPressed: () => _pdfViewerController.nextPage(),
                  ),
                  IconButton(
                    icon: const Icon(Icons.last_page),
                    // @button Viewer: user tap action
                    onPressed: () => _pdfViewerController.lastPage(),
                  ),
                ],
              ),
            )
          : null,
    );
  }

  // ==========================================================================
  // TEXT & CODE VIEWER
  // ==========================================================================
  Widget _buildTextViewer(bool isDark) {
    final lines = (_textContent ?? '').split('\n');

    return Column(
      children: [
        // Text Toolbar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          // @color Viewer: UI color styling
          color: isDark ? const Color(0xFF1E2633) : const Color(0xFFF6ECE3),
          child: Row(
            children: [
              Text('${lines.length} lines', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.text_decrease_rounded, size: 18),
                tooltip: 'Decrease font size',
                // @button Viewer: user tap action
                onPressed: () => setState(() => _textFontSize = (_textFontSize - 1).clamp(10.0, 26.0)),
              ),
              Text('${_textFontSize.toInt()} pt', style: const TextStyle(fontSize: 12)),
              IconButton(
                icon: const Icon(Icons.text_increase_rounded, size: 18),
                tooltip: 'Increase font size',
                // @button Viewer: user tap action
                onPressed: () => setState(() => _textFontSize = (_textFontSize + 1).clamp(10.0, 26.0)),
              ),
            ],
          ),
        ),

        // Text Content
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: SelectableText(
              _textContent ?? 'Loading file contents...',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: _textFontSize,
                height: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // OFFICE DOCUMENTS (.doc, .docx, .ppt, .pptx, .xls, .xlsx) HONEST VIEWER
  // ==========================================================================
  Widget _buildOfficeDocumentCard({
    required bool isDark,
    required IconData icon,
    required Color accentColor,
    required String formatLabel,
    required String appSuggestion,
    required String actionLabel,
  }) {
    final fileName = Uri.tryParse(widget.fileUrl)?.pathSegments.lastOrNull ?? widget.fileUrl.split('/').last;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              // @color Viewer: UI color styling
              color: isDark ? const Color(0xFF1E2633) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accentColor.withValues(alpha: 0.3)),
              boxShadow: [
                BoxShadow(
                  // @color Viewer: UI color styling
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(icon, color: accentColor, size: 44),
                ),
                const SizedBox(height: 16),
                if (widget.courseCode != null && widget.courseCode!.isNotEmpty)
                  Text(
                    widget.courseCode!,
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.bold,
                      color: accentColor,
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  widget.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: 'serif', fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  _officeFileSizeLabel != null ? '$formatLabel • $_officeFileSizeLabel' : formatLabel,
                  // @color Viewer: UI color styling
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: accentColor, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'File: $fileName\nBinary Office formats cannot be rendered directly inside the app. Open or download to view in $appSuggestion.',
                          // @color Viewer: UI color styling
                          style: TextStyle(fontSize: 12, height: 1.4, color: isDark ? Colors.white70 : Colors.black87),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentColor,
                    // @color Viewer: UI color styling
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  // @button Viewer: user tap action
                  onPressed: _launchExternalUrl,
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text(actionLabel, style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWordDocViewer(bool isDark) {
    return _buildOfficeDocumentCard(
      isDark: isDark,
      icon: Icons.description_rounded,
      // @color Viewer: UI color styling
      accentColor: Colors.blue.shade700,
      formatLabel: 'Microsoft Word Document (.doc / .docx)',
      appSuggestion: 'Microsoft Word or LibreOffice Writer',
      actionLabel: 'Open / Download Word Document',
    );
  }

  Widget _buildPresentationViewer(bool isDark) {
    return _buildOfficeDocumentCard(
      isDark: isDark,
      icon: Icons.slideshow_rounded,
      // @color Viewer: UI color styling
      accentColor: Colors.orange.shade800,
      formatLabel: 'PowerPoint Presentation (.ppt / .pptx)',
      appSuggestion: 'PowerPoint, Google Slides, or LibreOffice Impress',
      actionLabel: 'Open / Download Slides',
    );
  }

  Widget _buildSpreadsheetViewer(bool isDark) {
    return _buildOfficeDocumentCard(
      isDark: isDark,
      icon: Icons.table_chart_rounded,
      // @color Viewer: UI color styling
      accentColor: Colors.green.shade700,
      formatLabel: 'Excel Spreadsheet (.xls / .xlsx)',
      appSuggestion: 'Excel, Google Sheets, or LibreOffice Calc',
      actionLabel: 'Open / Download Spreadsheet',
    );
  }

  // ==========================================================================
  // GENERIC VIEWER
  // ==========================================================================
  Widget _buildGenericDocumentViewer(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // @color Viewer: UI color styling
            const Icon(Icons.insert_drive_file_outlined, size: 64, color: Colors.blueGrey),
            const SizedBox(height: 16),
            Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            // @color Viewer: UI color styling
            Text('Ready to open or download', style: TextStyle(color: Colors.grey.shade500)),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              // @button Viewer: user tap action
              onPressed: _launchExternalUrl,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open / Download File'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _explainCurrentPage() async {
    String textToExplain = _selectedText;
    if (textToExplain.isEmpty && widget.resourceId != null) {
      try {
        final currentPage = _pdfViewerController.pageNumber > 0
            ? _pdfViewerController.pageNumber
            : (_pageNumber > 0 ? _pageNumber : 1);
        final content = await ref.read(aiRepositoryProvider).fetchResourceContent(
              widget.resourceId!,
              page: currentPage,
            );
        final matched = content.pages.where((p) => p.page == currentPage);
        textToExplain = matched.isNotEmpty
            ? matched.first.text
            : (content.pages.isNotEmpty ? content.pages.first.text : content.fullText);
      } catch (_) {}
    }
    if (textToExplain.isEmpty) {
      textToExplain = _textContent ?? '';
    }
    if (textToExplain.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No text available on this page to explain.')),
        );
      }
      return;
    }
    if (mounted) {
      _openExplainSheet(textToExplain);
    }
  }

  void _openExplainSheet(String textToExplain) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _ExplainBottomSheet(
        textToExplain: textToExplain,
        courseCode: widget.courseCode ?? 'COURSE',
        onExplain: (level) => ref.read(vaultAiServiceProvider).explainSnippet(
              snippet: textToExplain,
              language: StudyLanguage.english,
              level: level,
            ),
      ),
    );
  }
}

// @screen ExplainBottomSheet: ExplainBottomSheet widget
class _ExplainBottomSheet extends StatefulWidget {
  final String textToExplain;
  final String courseCode;
  final Future<String> Function(String level) onExplain;

  const _ExplainBottomSheet({
    required this.textToExplain,
    required this.courseCode,
    required this.onExplain,
  });

  @override
  State<_ExplainBottomSheet> createState() => _ExplainBottomSheetState();
}

class _ExplainBottomSheetState extends State<_ExplainBottomSheet> {
  String _level = 'Normal';
  late Future<String> _explainFuture;

  @override
  void initState() {
    super.initState();
    _explainFuture = _loadLevelAndExplain();
  }

  Future<String> _loadLevelAndExplain() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('explain_level');
      if (saved != null && saved.isNotEmpty) {
        _level = saved;
      }
    } catch (_) {}
    if (mounted) setState(() {});
    return widget.onExplain(_level);
  }

  Future<void> _selectLevel(String lvl) async {
    if (lvl == _level) return;
    setState(() {
      _level = lvl;
      _explainFuture = widget.onExplain(_level);
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('explain_level', lvl);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: FutureBuilder<String>(
          future: _explainFuture,
          builder: (ctx, snap) {
            final answer = snap.data ?? '';
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('Explain at my level', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                    if (snap.connectionState == ConnectionState.done && answer.isNotEmpty)
                      TextButton.icon(
                        // @button ExplainBottomSheet: user tap action
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: answer));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Copied to clipboard')),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('Copy'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: ['Beginner', 'Normal', 'Exam-ready'].map((lvl) {
                    return ChoiceChip(
                      label: Text(lvl, style: const TextStyle(fontSize: 12)),
                      selected: lvl == _level,
                      onSelected: (_) => _selectLevel(lvl),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                if (snap.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (snap.hasError)
                  // @color ExplainBottomSheet: UI color styling
                  Text('Failed to explain: ${snap.error}', style: const TextStyle(color: Colors.red))
                else
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.45),
                    child: SingleChildScrollView(
                      child: SelectableText(answer, style: const TextStyle(fontSize: 14, height: 1.5)),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}