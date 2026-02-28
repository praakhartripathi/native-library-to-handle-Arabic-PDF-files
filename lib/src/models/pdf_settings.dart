/// Essential native PDF settings exposed to Flutter.
class PdfViewerSettings {
  const PdfViewerSettings({
    this.enableArabicShaping = true,
    this.enableRtlLayout = true,
    this.enableTextSelection = true,
    this.enableSearch = true,
    this.enableZoom = true,
    this.enableDoubleTapZoom = true,
    this.enablePageSnap = false,
    this.enableNightMode = false,
    this.maxZoomScale = 4,
    this.minZoomScale = 1,
    this.defaultZoomScale = 1,
  });

  final bool enableArabicShaping;
  final bool enableRtlLayout;
  final bool enableTextSelection;
  final bool enableSearch;
  final bool enableZoom;
  final bool enableDoubleTapZoom;
  final bool enablePageSnap;
  final bool enableNightMode;
  final double maxZoomScale;
  final double minZoomScale;
  final double defaultZoomScale;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'enableArabicShaping': enableArabicShaping,
        'enableRtlLayout': enableRtlLayout,
        'enableTextSelection': enableTextSelection,
        'enableSearch': enableSearch,
        'enableZoom': enableZoom,
        'enableDoubleTapZoom': enableDoubleTapZoom,
        'enablePageSnap': enablePageSnap,
        'enableNightMode': enableNightMode,
        'maxZoomScale': maxZoomScale,
        'minZoomScale': minZoomScale,
        'defaultZoomScale': defaultZoomScale,
      };
}
