import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controller/pdf_controller.dart';
import '../models/pdf_annotation.dart';
import '../models/pdf_settings.dart';

class ArabicPdfView extends StatefulWidget {
  const ArabicPdfView({
    super.key,
    required this.documentId,
    required this.source,
    required this.controller,
    this.settings = const PdfViewerSettings(),
    this.initialAnnotations = const <PdfAnnotation>[],
    this.onAnnotationsChanged,
  });

  final String documentId;
  final String source;
  final ArabicPdfController controller;
  final PdfViewerSettings settings;
  final List<PdfAnnotation> initialAnnotations;
  final AnnotationListCallback? onAnnotationsChanged;

  @override
  State<ArabicPdfView> createState() => _ArabicPdfViewState();
}

class _ArabicPdfViewState extends State<ArabicPdfView> {
  @override
  void initState() {
    super.initState();
    widget.controller.bind(
      documentId: widget.documentId,
      source: widget.source,
      settings: widget.settings,
      initialAnnotations: widget.initialAnnotations,
      onAnnotationsChanged: widget.onAnnotationsChanged,
    );
  }

  @override
  void didUpdateWidget(covariant ArabicPdfView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool documentChanged = oldWidget.documentId != widget.documentId ||
        oldWidget.source != widget.source;
    if (documentChanged) {
      widget.controller.bind(
        documentId: widget.documentId,
        source: widget.source,
        settings: widget.settings,
        initialAnnotations: widget.initialAnnotations,
        onAnnotationsChanged: widget.onAnnotationsChanged,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const String viewType = 'native_arabic_pdf/view';
    final Map<String, dynamic> creationParams = <String, dynamic>{
      'documentId': widget.documentId,
      'source': widget.source,
      'settings': widget.settings.toMap(),
      'annotations': widget.initialAnnotations
          .map((PdfAnnotation a) => a.toMap())
          .toList(growable: false),
    };

    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidView(
        viewType: viewType,
        creationParams: creationParams,
        creationParamsCodec: const StandardMessageCodec(),
      );
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return UiKitView(
        viewType: viewType,
        creationParams: creationParams,
        creationParamsCodec: const StandardMessageCodec(),
      );
    }

    return const Center(
      child: Text(
        'native_arabic_pdf supports Android and iOS platform views only.',
      ),
    );
  }
}
