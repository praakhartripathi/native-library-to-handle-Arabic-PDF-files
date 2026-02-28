import 'dart:async';

import 'package:flutter/services.dart';

import '../models/pdf_annotation.dart';
import '../models/pdf_settings.dart';

class NativePdfChannel {
  NativePdfChannel({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methodChannel =
            methodChannel ?? const MethodChannel('native_arabic_pdf/methods'),
        _eventChannel =
            eventChannel ?? const EventChannel('native_arabic_pdf/events');

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;

  Stream<Map<String, dynamic>> eventStream() {
    return _eventChannel
        .receiveBroadcastStream()
        .map((dynamic e) => (e as Map<Object?, Object?>).cast<String, dynamic>());
  }

  Future<void> openDocument({
    required String documentId,
    required String source,
    required PdfViewerSettings settings,
    required List<PdfAnnotation> annotations,
  }) {
    return _methodChannel.invokeMethod<void>('openDocument', <String, dynamic>{
      'documentId': documentId,
      'source': source,
      'settings': settings.toMap(),
      'annotations': annotations.map((PdfAnnotation a) => a.toMap()).toList(),
    });
  }

  Future<void> setAnnotations({
    required String documentId,
    required List<PdfAnnotation> annotations,
  }) {
    return _methodChannel.invokeMethod<void>('setAnnotations', <String, dynamic>{
      'documentId': documentId,
      'annotations': annotations.map((PdfAnnotation a) => a.toMap()).toList(),
    });
  }

  Future<List<PdfAnnotation>> getAnnotations(String documentId) async {
    final List<dynamic>? raw = await _methodChannel
        .invokeMethod<List<dynamic>>('getAnnotations', <String, dynamic>{
      'documentId': documentId,
    });

    return (raw ?? <dynamic>[])
        .map((dynamic e) => PdfAnnotation.fromMap(
            (e as Map<Object?, Object?>).cast<String, dynamic>()))
        .toList(growable: false);
  }

  Future<void> addAnnotation({
    required String documentId,
    required PdfAnnotation annotation,
  }) {
    return _methodChannel.invokeMethod<void>('addAnnotation', <String, dynamic>{
      'documentId': documentId,
      'annotation': annotation.toMap(),
    });
  }

  Future<void> removeAnnotation({
    required String documentId,
    required String annotationId,
  }) {
    return _methodChannel
        .invokeMethod<void>('removeAnnotation', <String, dynamic>{
      'documentId': documentId,
      'annotationId': annotationId,
    });
  }
}
