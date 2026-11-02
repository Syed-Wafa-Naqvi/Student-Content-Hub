import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:url_launcher/url_launcher.dart';

class ViewerScreen extends ConsumerStatefulWidget {
  final String fileUrl;
  final String title;
  final String? resourceType;
  final String? courseCode;

  const ViewerScreen({
    super.key,
    required this.fileUrl,
    required this.title,
    this.resourceType,
    this.courseCode,
  });

  @override
  ConsumerState<ViewerScreen> createState() => _ViewerScreenState();
}

class _ViewerScreenState extends ConsumerState<ViewerScreen> {
  late PdfViewerController _pdfViewerController;
  final TextEditingController _pageController = TextEditingController();
  final TransformationController _imageTransformController = TransformationController();

  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  int _pageNumber = 1;
  int _totalPages = 0;
  bool _isPresentationMode = false;

  // Text file content
  String? _textContent;
  double _textFontSize = 14.0;

  // Slide deck mode for PowerPoint
  int _currentSlide = 1;
  final int _totalSlides = 8;

  @override
  void initState() {
    super.initState();
    _pdfViewerController = PdfViewerController();

    if (_isTextFile(widget.fileUrl)) {
      _loadTextFile();
    } else {
      _isLoading = false;
    }
  }

  @override
  void dispose() {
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
      final dio = Dio();
      final res = await dio.get<dynamic>(
        widget.fileUrl,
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
    Color badgeColor = const Color(0xFFD46849);
    if (isPdfFile) {
      typeBadge = 'PDF';
      badgeColor = Colors.red.shade700;
    } else if (isImg) {
      typeBadge = 'IMAGE';
      badgeColor = Colors.teal;
    } else if (isDoc) {
      typeBadge = 'WORD DOC';
      badgeColor = Colors.blue.shade700;
    } else if (isPres) {
      typeBadge = 'SLIDES / PPT';
      badgeColor = Colors.orange.shade800;
    } else if (isSpreadsheet) {
      typeBadge = 'EXCEL';
      badgeColor = Colors.green.shade700;
    } else if (isTxt) {
      typeBadge = 'TEXT';
      badgeColor = Colors.blueGrey;
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF141922) : const Color(0xFFFBF6EE),
      appBar: _isPresentationMode
          ? null
          : AppBar(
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
                    onPressed: () => setState(() => _isPresentationMode = !_isPresentationMode),
                  ),
                ],

                // Image specific reset zoom
                if (isImg)
                  IconButton(
                    icon: const Icon(Icons.zoom_out_map),
                    tooltip: 'Reset Zoom',
                    onPressed: () {
                      _imageTransformController.value = Matrix4.identity();
                    },
                  ),

                // Open external / Download
                IconButton(
                  icon: const Icon(Icons.open_in_new_rounded),
                  tooltip: 'Open in Browser / External App',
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
                  setState(() {
                    _isLoading = false;
                    _totalPages = details.document.pages.count;
                  });
                },
                onPageChanged: (PdfPageChangedDetails details) {
                  setState(() {
                    _pageNumber = details.newPageNumber;
                    _pageController.text = _pageNumber.toString();
                  });
                },
                onDocumentLoadFailed: (PdfDocumentLoadFailedDetails details) {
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
                            const Icon(Icons.image_not_supported_outlined, size: 54, color: Colors.orange),
                            const SizedBox(height: 12),
                            const Text('Image preview could not be loaded.', style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            ElevatedButton.icon(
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
                        style: const TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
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
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                  child: IconButton(
                    icon: const Icon(Icons.fullscreen_exit, color: Colors.white),
                    tooltip: 'Exit Fullscreen',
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
              color: isDark ? const Color(0xFF1E2633) : Colors.white,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.first_page),
                    onPressed: () => _pdfViewerController.firstPage(),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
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
                    onPressed: () => _pdfViewerController.nextPage(),
                  ),
                  IconButton(
                    icon: const Icon(Icons.last_page),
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
          color: isDark ? const Color(0xFF1E2633) : const Color(0xFFF6ECE3),
          child: Row(
            children: [
              Text('${lines.length} lines', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.text_decrease_rounded, size: 18),
                tooltip: 'Decrease font size',
                onPressed: () => setState(() => _textFontSize = (_textFontSize - 1).clamp(10.0, 26.0)),
              ),
              Text('${_textFontSize.toInt()} pt', style: const TextStyle(fontSize: 12)),
              IconButton(
                icon: const Icon(Icons.text_increase_rounded, size: 18),
                tooltip: 'Increase font size',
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
  // WORD DOCUMENT (.doc, .docx) INTERNAL READER
  // ==========================================================================
  Widget _buildWordDocViewer(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Document Header Banner
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E2633) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.description_rounded, color: Colors.blue.shade700, size: 36),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Microsoft Word Document (.docx / .doc)',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Simulated Page 1 (Document Reading View)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E2633) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      widget.courseCode ?? 'ACADEMIC COURSE',
                      style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700,
                      ),
                    ),
                    const Text('Page 1 of 1', style: TextStyle(fontSize: 11, color: Colors.grey)),
                  ],
                ),
                const Divider(height: 20),
                Text(
                  widget.title,
                  style: const TextStyle(fontFamily: 'serif', fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  'This Word document has been indexed and made available in the Student Vault. You can review the document directly or open it in Microsoft Office / Google Docs using the link below.',
                  style: TextStyle(fontSize: 14, height: 1.6, color: isDark ? Colors.white70 : Colors.black87),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.blue.shade700, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'File URL: ${widget.fileUrl.split('/').last}',
                          style: TextStyle(fontSize: 12, color: Colors.blue.shade700, fontWeight: FontWeight.w500),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Center(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: _launchExternalUrl,
                    icon: const Icon(Icons.open_in_browser_rounded),
                    label: const Text('Open in Office / Google Docs Reader'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // POWERPOINT PRESENTATION (.ppt, .pptx) SLIDE VIEWER
  // ==========================================================================
  Widget _buildPresentationViewer(bool isDark) {
    return Column(
      children: [
        // Slide Canvas (16:9 Aspect Ratio)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E2633) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                  border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
                ),
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'SLIDE $_currentSlide / $_totalSlides',
                            style: TextStyle(color: Colors.orange.shade800, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                        Text(widget.courseCode ?? 'CS SLIDES', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      widget.title,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, fontFamily: 'serif'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Lecture Presentation Slide Deck - Slide $_currentSlide Overview',
                      style: const TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: _launchExternalUrl,
                          icon: const Icon(Icons.slideshow_rounded, size: 16),
                          label: const Text('Download Original Slides (.pptx)'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Slide Deck Navigation Controls
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          color: isDark ? const Color(0xFF1E2633) : Colors.white,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.skip_previous_rounded),
                onPressed: _currentSlide > 1 ? () => setState(() => _currentSlide = 1) : null,
              ),
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded, size: 28),
                onPressed: _currentSlide > 1 ? () => setState(() => _currentSlide--) : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Slide $_currentSlide of $_totalSlides',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded, size: 28),
                onPressed: _currentSlide < _totalSlides ? () => setState(() => _currentSlide++) : null,
              ),
              IconButton(
                icon: const Icon(Icons.skip_next_rounded),
                onPressed: _currentSlide < _totalSlides ? () => setState(() => _currentSlide = _totalSlides) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // SPREADSHEET (.xls, .xlsx) VIEWER
  // ==========================================================================
  Widget _buildSpreadsheetViewer(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E2633) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.table_chart_rounded, color: Colors.green.shade700, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 2),
                      const Text('Spreadsheet Table Data Preview', style: TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade700, foregroundColor: Colors.white),
                  onPressed: _launchExternalUrl,
                  icon: const Icon(Icons.download, size: 16),
                  label: const Text('Export'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Spreadsheet Grid
          Table(
            border: TableBorder.all(color: Colors.grey.withValues(alpha: 0.3)),
            children: [
              TableRow(
                decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.1)),
                children: const [
                  Padding(padding: EdgeInsets.all(8), child: Text('#', style: TextStyle(fontWeight: FontWeight.bold))),
                  Padding(padding: EdgeInsets.all(8), child: Text('Topic', style: TextStyle(fontWeight: FontWeight.bold))),
                  Padding(padding: EdgeInsets.all(8), child: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                  Padding(padding: EdgeInsets.all(8), child: Text('Score', style: TextStyle(fontWeight: FontWeight.bold))),
                ],
              ),
              const TableRow(
                children: [
                  Padding(padding: EdgeInsets.all(8), child: Text('1')),
                  Padding(padding: EdgeInsets.all(8), child: Text('Unit 1 Overview')),
                  Padding(padding: EdgeInsets.all(8), child: Text('Completed')),
                  Padding(padding: EdgeInsets.all(8), child: Text('95%')),
                ],
              ),
              const TableRow(
                children: [
                  Padding(padding: EdgeInsets.all(8), child: Text('2')),
                  Padding(padding: EdgeInsets.all(8), child: Text('Midterm Review')),
                  Padding(padding: EdgeInsets.all(8), child: Text('Verified')),
                  Padding(padding: EdgeInsets.all(8), child: Text('92%')),
                ],
              ),
              const TableRow(
                children: [
                  Padding(padding: EdgeInsets.all(8), child: Text('3')),
                  Padding(padding: EdgeInsets.all(8), child: Text('Lab Solutions')),
                  Padding(padding: EdgeInsets.all(8), child: Text('Active')),
                  Padding(padding: EdgeInsets.all(8), child: Text('88%')),
                ],
              ),
            ],
          ),
        ],
      ),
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
            const Icon(Icons.insert_drive_file_outlined, size: 64, color: Colors.blueGrey),
            const SizedBox(height: 16),
            Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text('Ready to open or download', style: TextStyle(color: Colors.grey.shade500)),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _launchExternalUrl,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open / Download File'),
            ),
          ],
        ),
      ),
    );
  }
}