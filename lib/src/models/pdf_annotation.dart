import 'dart:convert';

/// Supported annotation kinds exposed by the native viewer.
enum PdfAnnotationType {
  highlight,
  note,
  freeText,
  ink,
  underline,
  strikeout,
  shape,
}

class PdfPoint {
  const PdfPoint({required this.x, required this.y});

  final double x;
  final double y;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'x': x,
        'y': y,
      };

  factory PdfPoint.fromMap(Map<String, dynamic> map) {
    return PdfPoint(
      x: (map['x'] as num).toDouble(),
      y: (map['y'] as num).toDouble(),
    );
  }
}

class PdfRect {
  const PdfRect({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'left': left,
        'top': top,
        'right': right,
        'bottom': bottom,
      };

  factory PdfRect.fromMap(Map<String, dynamic> map) {
    return PdfRect(
      left: (map['left'] as num).toDouble(),
      top: (map['top'] as num).toDouble(),
      right: (map['right'] as num).toDouble(),
      bottom: (map['bottom'] as num).toDouble(),
    );
  }
}

/// Generic annotation payload for saving/restoring state.
class PdfAnnotation {
  const PdfAnnotation({
    required this.id,
    required this.page,
    required this.type,
    this.author,
    this.colorHex,
    this.opacity,
    this.text,
    this.modifiedAtEpochMs,
    this.rect,
    this.points = const <PdfPoint>[],
    this.customData = const <String, dynamic>{},
  });

  final String id;
  final int page;
  final PdfAnnotationType type;
  final String? author;
  final String? colorHex;
  final double? opacity;
  final String? text;
  final int? modifiedAtEpochMs;
  final PdfRect? rect;
  final List<PdfPoint> points;
  final Map<String, dynamic> customData;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'page': page,
        'type': type.name,
        'author': author,
        'colorHex': colorHex,
        'opacity': opacity,
        'text': text,
        'modifiedAtEpochMs': modifiedAtEpochMs,
        'rect': rect?.toMap(),
        'points': points.map((PdfPoint p) => p.toMap()).toList(),
        'customData': customData,
      };

  factory PdfAnnotation.fromMap(Map<String, dynamic> map) {
    return PdfAnnotation(
      id: map['id'] as String,
      page: map['page'] as int,
      type: PdfAnnotationType.values.firstWhere(
        (PdfAnnotationType t) => t.name == map['type'],
        orElse: () => PdfAnnotationType.note,
      ),
      author: map['author'] as String?,
      colorHex: map['colorHex'] as String?,
      opacity: (map['opacity'] as num?)?.toDouble(),
      text: map['text'] as String?,
      modifiedAtEpochMs: map['modifiedAtEpochMs'] as int?,
      rect: map['rect'] == null
          ? null
          : PdfRect.fromMap((map['rect'] as Map).cast<String, dynamic>()),
      points: (map['points'] as List<dynamic>? ?? <dynamic>[])
          .map((dynamic e) =>
              PdfPoint.fromMap((e as Map<Object?, Object?>).cast<String, dynamic>()))
          .toList(growable: false),
      customData: (map['customData'] as Map<Object?, Object?>? ??
              <Object?, Object?>{})
          .cast<String, dynamic>(),
    );
  }

  String toJson() => jsonEncode(toMap());

  factory PdfAnnotation.fromJson(String source) =>
      PdfAnnotation.fromMap(jsonDecode(source) as Map<String, dynamic>);
}
