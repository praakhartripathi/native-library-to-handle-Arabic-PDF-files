# native_arabic_pdf

Flutter bridge for native PDF rendering with Arabic/RTL support and full annotation round-trip.

## What this package gives you

1. Flutter-side API (`ArabicPdfView`, `ArabicPdfController`, models, settings)
2. Annotation serialization/deserialization for save/restore
3. Channel contract for native Android/iOS implementation

This repository now includes working native plugin sources for Android and iOS:

- Android engine: `PdfRenderer` + annotation overlay
- iOS engine: `PDFKit` (`PDFView` + `PDFAnnotation`)

Both sides use the same channel JSON shape as `PdfAnnotation`.

## Features

- Arabic-friendly settings (`enableArabicShaping`, `enableRtlLayout`)
- Annotation support: `highlight`, `note`, `freeText`, `ink`, `underline`, `strikeout`, `shape`
- Annotation callbacks from native side (`annotationsChanged` event)
- Re-open documents with previously saved annotations (`initialAnnotations`)
- Runtime controls via `ArabicPdfController`

## Install in another Flutter app

1. Add dependency in your app `pubspec.yaml`:

```yaml
dependencies:
  native_arabic_pdf:
    git:
      url: git@github.com:praakhartripathi/native-library-to-handle-Arabic-PDF-files.git
      ref: main
```

2. Run:

```bash
flutter pub get
```

You do not need to add channel code in the app; plugin registration is automatic.

## Native files included

- Android plugin: `android/src/main/kotlin/com/praakhartripathi/native_arabic_pdf/NativeArabicPdfPlugin.kt`
- iOS plugin: `ios/Classes/NativeArabicPdfPlugin.swift`
- Plugin config: `pubspec.yaml`

## Annotation mapping contract

- `rect` coordinates are normalized (`0.0` to `1.0`) relative to page/view size.
- `points` for `ink` are also normalized.
- `id`, `type`, `page`, `text`, `colorHex`, `opacity`, `customData` are round-tripped.
- Native emits `annotationsChanged` after add/remove/set and long-press note creation.

## Flutter usage

```dart
import 'package:flutter/material.dart';
import 'package:native_arabic_pdf/native_arabic_pdf.dart';

class PdfPage extends StatefulWidget {
  const PdfPage({super.key});

  @override
  State<PdfPage> createState() => _PdfPageState();
}

class _PdfPageState extends State<PdfPage> {
  final ArabicPdfController controller = ArabicPdfController();
  List<PdfAnnotation> savedAnnotations = const <PdfAnnotation>[];

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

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
      initialAnnotations: savedAnnotations,
      onAnnotationsChanged: (List<PdfAnnotation> updated) {
        setState(() => savedAnnotations = updated);
      },
    );
  }
}
```

## Native channel contract

Method channel: `native_arabic_pdf/methods`

- `openDocument`
- `setAnnotations`
- `getAnnotations`
- `addAnnotation`
- `removeAnnotation`

Event channel: `native_arabic_pdf/events`

Emit this when annotations change:

```json
{
  "type": "annotationsChanged",
  "documentId": "invoice-ar-001",
  "annotations": []
}
```

Platform view type required by Flutter widget:

- `native_arabic_pdf/view`

## Android implementation

- File: `android/src/main/kotlin/com/praakhartripathi/native_arabic_pdf/NativeArabicPdfPlugin.kt`
- Uses `PdfRenderer` for rendering and an overlay for highlight/note/ink drawing.
- Long-press on view creates a `note` annotation and emits callback.

## iOS implementation

- File: `ios/Classes/NativeArabicPdfPlugin.swift`
- Uses `PDFKit` (`PDFView` + `PDFAnnotation`) for rendering and native annotations.
- Long-press on view creates a `note` annotation and emits callback.

## End-to-end flow for other developers

1. Open PDF in Flutter with `initialAnnotations` loaded from your DB/API.
2. Native layer draws PDF and existing annotations.
3. User adds/edits/removes highlight or notes.
4. Native emits `annotationsChanged` event.
5. Flutter callback receives updated list and persists it.
6. On next open, pass the saved list again through `initialAnnotations`.
