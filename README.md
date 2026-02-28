# native_arabic_pdf

Flutter bridge for native PDF rendering with Arabic/RTL support and full annotation round-trip.

## Features

- Arabic-friendly settings (`enableArabicShaping`, `enableRtlLayout`)
- Annotation support: `highlight`, `note`, `freeText`, `ink`, `underline`, `strikeout`, `shape`
- Annotation callbacks from native side (`annotationsChanged` event)
- Re-open documents with previously saved annotations (`initialAnnotations`)
- Runtime controls via `ArabicPdfController`

## Install

Add local package or publish this package and depend on it from your app.

## Basic usage

```dart
import 'package:flutter/material.dart';
import 'package:native_arabic_pdf/native_arabic_pdf.dart';

class PdfPage extends StatefulWidget {
  const PdfPage({super.key});

  @override
  State<PdfPage> createState() => _PdfPageState();
}

class _PdfPageState extends State<PdfPage> {
  final controller = ArabicPdfController();
  List<PdfAnnotation> annotations = const [];

  @override
  Widget build(BuildContext context) {
    return ArabicPdfView(
      documentId: 'invoice-ar-001',
      source: '/storage/emulated/0/Download/sample_arabic.pdf',
      controller: controller,
      settings: const PdfViewerSettings(
        enableArabicShaping: true,
        enableRtlLayout: true,
      ),
      initialAnnotations: annotations,
      onAnnotationsChanged: (updated) {
        setState(() => annotations = updated);
      },
    );
  }
}
```

## Native implementation contract

Implement these method channel handlers (`native_arabic_pdf/methods`):

- `openDocument`
- `setAnnotations`
- `getAnnotations`
- `addAnnotation`
- `removeAnnotation`

Emit events from `native_arabic_pdf/events` with structure:

```json
{
  "type": "annotationsChanged",
  "documentId": "invoice-ar-001",
  "annotations": [ ... ]
}
```

Platform view type expected by Flutter widget:

- `native_arabic_pdf/view`

## Notes

This package currently provides the Flutter API + contract layer. You plug in native Android/iOS PDF engines (e.g., PDFKit, PSPDFKit, PDFium-based engine) behind the specified channels and view type.
