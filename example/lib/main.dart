import 'package:flutter/material.dart';
import 'package:native_arabic_pdf/native_arabic_pdf.dart';

void main() {
  runApp(const MaterialApp(home: PdfDemoPage()));
}

class PdfDemoPage extends StatefulWidget {
  const PdfDemoPage({super.key});

  @override
  State<PdfDemoPage> createState() => _PdfDemoPageState();
}

class _PdfDemoPageState extends State<PdfDemoPage> {
  final ArabicPdfController _controller = ArabicPdfController();
  List<PdfAnnotation> _annotations = const <PdfAnnotation>[];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Arabic PDF Demo')),
      body: ArabicPdfView(
        documentId: 'doc-1',
        source: '/path/to/arabic.pdf',
        controller: _controller,
        settings: const PdfViewerSettings(
          enableArabicShaping: true,
          enableRtlLayout: true,
          enableSearch: true,
          enableTextSelection: true,
        ),
        initialAnnotations: _annotations,
        onAnnotationsChanged: (List<PdfAnnotation> updated) {
          setState(() => _annotations = updated);
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final PdfAnnotation note = PdfAnnotation(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            page: 0,
            type: PdfAnnotationType.note,
            text: 'Arabic note',
          );
          await _controller.addAnnotation(documentId: 'doc-1', annotation: note);
        },
        child: const Icon(Icons.note_add_outlined),
      ),
    );
  }
}
