import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/app_copy.dart';
import '../../widgets/async_blocks.dart';

/// Opens an attached prescription photo, lab report image or PDF.
/// [loader] downloads the file (with the user's login) when the screen opens.
void openFileViewer(
  BuildContext context, {
  required String title,
  required Future<Uint8List> Function() loader,
  required bool isPdf,
}) {
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => FileViewerScreen(title: title, loader: loader, isPdf: isPdf)),
  );
}

class FileViewerScreen extends StatefulWidget {
  final String title;
  final Future<Uint8List> Function() loader;
  final bool isPdf;

  const FileViewerScreen({super.key, required this.title, required this.loader, required this.isPdf});

  @override
  State<FileViewerScreen> createState() => _FileViewerScreenState();
}

class _FileViewerScreenState extends State<FileViewerScreen> {
  Uint8List? _bytes;
  PdfControllerPinch? _pdf;
  String? _error;
  bool _loading = true;
  int _page = 1;
  int _pages = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pdf?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bytes = await widget.loader();
      if (!mounted) return;
      _pdf?.dispose();
      _pdf = widget.isPdf ? PdfControllerPinch(document: PdfDocument.openData(bytes)) : null;
      setState(() => _bytes = bytes);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.sectionHeading),
        actions: [
          if (widget.isPdf && _pages > 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text('Page $_page of $_pages', style: AppTextStyles.small),
              ),
            ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingBlock();
    if (_error != null || _bytes == null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: ErrorBlock(title: "We couldn't open this file", message: _error ?? AppCopy.requestFailed, onRetry: _load),
      );
    }
    if (widget.isPdf && _pdf != null) {
      return PdfViewPinch(
        controller: _pdf!,
        onDocumentLoaded: (document) {
          if (mounted) setState(() => _pages = document.pagesCount);
        },
        onPageChanged: (page) {
          if (mounted) setState(() => _page = page);
        },
        onDocumentError: (_) {
          if (mounted) setState(() => _error = "This PDF couldn't be displayed.");
        },
      );
    }
    return InteractiveViewer(
      minScale: 1,
      maxScale: 5,
      child: Center(
        child: Image.memory(
          _bytes!,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Padding(
            padding: const EdgeInsets.all(24),
            child: Text("This image couldn't be displayed.", style: AppTextStyles.body),
          ),
        ),
      ),
    );
  }
}
