import 'dart:async';

import '../channel/native_pdf_channel.dart';
import '../models/pdf_annotation.dart';
import '../models/pdf_settings.dart';

typedef AnnotationListCallback = void Function(List<PdfAnnotation> annotations);

class ArabicPdfController {
  ArabicPdfController({NativePdfChannel? channel})
      : _channel = channel ?? NativePdfChannel();

  final NativePdfChannel _channel;

  StreamSubscription<Map<String, dynamic>>? _eventSub;

  Future<void> bind({
    required String documentId,
    required String source,
    required PdfViewerSettings settings,
    List<PdfAnnotation> initialAnnotations = const <PdfAnnotation>[],
    AnnotationListCallback? onAnnotationsChanged,
  }) async {
    await _channel.openDocument(
      documentId: documentId,
      source: source,
      settings: settings,
      annotations: initialAnnotations,
    );

    _eventSub?.cancel();
    _eventSub = _channel.eventStream().listen((Map<String, dynamic> event) {
      final String? eventDocumentId = event['documentId'] as String?;
      if (eventDocumentId != documentId) {
        return;
      }

      if (event['type'] == 'annotationsChanged' && onAnnotationsChanged != null) {
        final List<dynamic> list = event['annotations'] as List<dynamic>? ??
            const <dynamic>[];
        final List<PdfAnnotation> parsed = list
            .map((dynamic e) => PdfAnnotation.fromMap(
                (e as Map<Object?, Object?>).cast<String, dynamic>()))
            .toList(growable: false);
        onAnnotationsChanged(parsed);
      }
    });
  }

  Future<void> setAnnotations({
    required String documentId,
    required List<PdfAnnotation> annotations,
  }) {
    return _channel.setAnnotations(
      documentId: documentId,
      annotations: annotations,
    );
  }

  Future<void> addAnnotation({
    required String documentId,
    required PdfAnnotation annotation,
  }) {
    return _channel.addAnnotation(documentId: documentId, annotation: annotation);
  }

  Future<void> removeAnnotation({
    required String documentId,
    required String annotationId,
  }) {
    return _channel.removeAnnotation(
      documentId: documentId,
      annotationId: annotationId,
    );
  }

  Future<List<PdfAnnotation>> getAnnotations(String documentId) {
    return _channel.getAnnotations(documentId);
  }

  void dispose() {
    _eventSub?.cancel();
  }
}
