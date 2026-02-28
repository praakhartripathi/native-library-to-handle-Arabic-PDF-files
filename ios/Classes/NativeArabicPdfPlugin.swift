import Flutter
import PDFKit
import UIKit

public class NativeArabicPdfPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private static let methodChannelName = "native_arabic_pdf/methods"
  private static let eventChannelName = "native_arabic_pdf/events"
  private static let viewType = "native_arabic_pdf/view"

  private var eventSink: FlutterEventSink?
  private var sessions: [String: DocumentSession] = [:]
  private var activeViews: [String: WeakPdfView] = [:]

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = NativeArabicPdfPlugin()

    let methodChannel = FlutterMethodChannel(
      name: methodChannelName,
      binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(instance, channel: methodChannel)

    let eventChannel = FlutterEventChannel(
      name: eventChannelName,
      binaryMessenger: registrar.messenger())
    eventChannel.setStreamHandler(instance)

    let factory = NativePdfViewFactory(plugin: instance)
    registrar.register(factory, withId: viewType)
  }

  public func onMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "openDocument":
      guard let args = call.arguments as? [String: Any],
            let docId = args["documentId"] as? String,
            let source = args["source"] as? String else {
        result(FlutterError(code: "bad_args", message: "Missing documentId/source", details: nil))
        return
      }

      let settings = args["settings"] as? [String: Any] ?? [:]
      let annotationMaps = args["annotations"] as? [[String: Any]] ?? []
      sessions[docId] = DocumentSession(documentId: docId, source: source, settings: settings, annotations: annotationMaps)

      if let view = activeViews[docId]?.value {
        view.open(source: source)
        view.setAnnotations(annotationMaps)
      }

      result(nil)

    case "setAnnotations":
      guard let args = call.arguments as? [String: Any],
            let docId = args["documentId"] as? String else {
        result(FlutterError(code: "bad_args", message: "Missing documentId", details: nil))
        return
      }

      let annotationMaps = args["annotations"] as? [[String: Any]] ?? []
      var session = upsertSession(documentId: docId)
      session.annotations = annotationMaps
      sessions[docId] = session
      activeViews[docId]?.value?.setAnnotations(session.annotations)
      emitAnnotationsChanged(documentId: docId)
      result(nil)

    case "getAnnotations":
      guard let args = call.arguments as? [String: Any],
            let docId = args["documentId"] as? String else {
        result([])
        return
      }
      result(sessions[docId]?.annotations ?? [])

    case "addAnnotation":
      guard let args = call.arguments as? [String: Any],
            let docId = args["documentId"] as? String,
            let annotation = args["annotation"] as? [String: Any] else {
        result(FlutterError(code: "bad_args", message: "Missing documentId/annotation", details: nil))
        return
      }

      var session = upsertSession(documentId: docId)
      let id = annotation["id"] as? String
      session.annotations.removeAll { ($0["id"] as? String) == id }
      session.annotations.append(annotation)
      sessions[docId] = session

      activeViews[docId]?.value?.setAnnotations(session.annotations)
      emitAnnotationsChanged(documentId: docId)
      result(nil)

    case "removeAnnotation":
      guard let args = call.arguments as? [String: Any],
            let docId = args["documentId"] as? String,
            let annotationId = args["annotationId"] as? String else {
        result(FlutterError(code: "bad_args", message: "Missing documentId/annotationId", details: nil))
        return
      }

      var session = upsertSession(documentId: docId)
      session.annotations.removeAll { ($0["id"] as? String) == annotationId }
      sessions[docId] = session

      activeViews[docId]?.value?.setAnnotations(session.annotations)
      emitAnnotationsChanged(documentId: docId)
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    eventSink = events
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  fileprivate func attachView(documentId: String, view: NativePdfPlatformView) {
    activeViews[documentId] = WeakPdfView(value: view)

    if let session = sessions[documentId] {
      if !session.source.isEmpty {
        view.open(source: session.source)
      }
      view.setAnnotations(session.annotations)
    }
  }

  fileprivate func detachView(documentId: String) {
    activeViews.removeValue(forKey: documentId)
  }

  fileprivate func onUserAddedAnnotation(documentId: String, annotation: [String: Any]) {
    var session = upsertSession(documentId: documentId)
    let id = annotation["id"] as? String
    session.annotations.removeAll { ($0["id"] as? String) == id }
    session.annotations.append(annotation)
    sessions[documentId] = session
    emitAnnotationsChanged(documentId: documentId)
  }

  private func emitAnnotationsChanged(documentId: String) {
    let payload: [String: Any] = [
      "type": "annotationsChanged",
      "documentId": documentId,
      "annotations": sessions[documentId]?.annotations ?? []
    ]
    eventSink?(payload)
  }

  private func upsertSession(documentId: String) -> DocumentSession {
    if let existing = sessions[documentId] {
      return existing
    }

    let created = DocumentSession(documentId: documentId, source: "", settings: [:], annotations: [])
    sessions[documentId] = created
    return created
  }
}

private struct DocumentSession {
  let documentId: String
  var source: String
  var settings: [String: Any]
  var annotations: [[String: Any]]
}

private final class WeakPdfView {
  weak var value: NativePdfPlatformView?

  init(value: NativePdfPlatformView?) {
    self.value = value
  }
}

private final class NativePdfViewFactory: NSObject, FlutterPlatformViewFactory {
  private let plugin: NativeArabicPdfPlugin

  init(plugin: NativeArabicPdfPlugin) {
    self.plugin = plugin
    super.init()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    let params = args as? [String: Any] ?? [:]
    return NativePdfPlatformView(frame: frame, params: params, plugin: plugin)
  }
}

private final class NativePdfPlatformView: NSObject, FlutterPlatformView {
  private let container: UIView
  private let pdfView: PDFView
  private weak var plugin: NativeArabicPdfPlugin?
  private let documentId: String

  private var longPress: UILongPressGestureRecognizer?
  private var currentAnnotations: [[String: Any]] = []

  init(frame: CGRect, params: [String: Any], plugin: NativeArabicPdfPlugin) {
    self.container = UIView(frame: frame)
    self.pdfView = PDFView(frame: frame)
    self.plugin = plugin
    self.documentId = params["documentId"] as? String ?? UUID().uuidString

    super.init()

    pdfView.translatesAutoresizingMaskIntoConstraints = false
    pdfView.autoScales = true
    pdfView.displayMode = .singlePageContinuous
    pdfView.displayDirection = .vertical

    container.addSubview(pdfView)
    NSLayoutConstraint.activate([
      pdfView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      pdfView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
      pdfView.topAnchor.constraint(equalTo: container.topAnchor),
      pdfView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
    ])

    let gesture = UILongPressGestureRecognizer(target: self, action: #selector(onLongPress(_:)))
    pdfView.addGestureRecognizer(gesture)
    longPress = gesture

    plugin.attachView(documentId: documentId, view: self)

    if let source = params["source"] as? String, !source.isEmpty {
      open(source: source)
    }

    let initialAnnotations = params["annotations"] as? [[String: Any]] ?? []
    setAnnotations(initialAnnotations)
  }

  deinit {
    plugin?.detachView(documentId: documentId)
  }

  func view() -> UIView {
    container
  }

  func open(source: String) {
    let path = source.replacingOccurrences(of: "file://", with: "")
    let url = URL(fileURLWithPath: path)
    guard FileManager.default.fileExists(atPath: url.path),
          let document = PDFDocument(url: url) else {
      return
    }
    pdfView.document = document
  }

  func setAnnotations(_ channelMaps: [[String: Any]]) {
    currentAnnotations = channelMaps
    guard let document = pdfView.document else {
      return
    }

    clearManagedAnnotations(document: document)

    let annotations = channelMaps.compactMap { AnnotationMapper.fromChannelMap($0) }
    for ann in annotations {
      guard let page = document.page(at: ann.page) else { continue }
      let bounds = page.bounds(for: pdfView.displayBox)
      guard let pdfAnnotation = AnnotationMapper.toPdfAnnotation(ann, pageBounds: bounds) else { continue }
      page.addAnnotation(pdfAnnotation)
    }
  }

  @objc private func onLongPress(_ recognizer: UILongPressGestureRecognizer) {
    guard recognizer.state == .began,
          let page = pdfView.page(for: recognizer.location(in: pdfView), nearest: true) else {
      return
    }

    let pointOnView = recognizer.location(in: pdfView)
    let pagePoint = pdfView.convert(pointOnView, to: page)
    let pageBounds = page.bounds(for: pdfView.displayBox)

    let left = max(0, min(1, pagePoint.x / pageBounds.width))
    let top = max(0, min(1, pagePoint.y / pageBounds.height))

    let annotation: [String: Any] = [
      "id": UUID().uuidString,
      "page": pdfView.document?.index(for: page) ?? 0,
      "type": "note",
      "text": "Note",
      "rect": [
        "left": left,
        "top": top,
        "right": min(1, left + 0.12),
        "bottom": min(1, top + 0.08)
      ],
      "colorHex": "#F59E0B",
      "opacity": 1.0,
      "points": [],
      "customData": [:]
    ]

    plugin?.onUserAddedAnnotation(documentId: documentId, annotation: annotation)
    var updated = currentAnnotations
    updated.removeAll { ($0["id"] as? String) == (annotation["id"] as? String) }
    updated.append(annotation)
    setAnnotations(updated)
  }

  private func clearManagedAnnotations(document: PDFDocument) {
    let pageCount = document.pageCount
    for index in 0..<pageCount {
      guard let page = document.page(at: index) else { continue }
      let managed = page.annotations.filter { annotation in
        annotation.userName?.hasPrefix(AnnotationMapper.managedPrefix) == true
      }
      managed.forEach { page.removeAnnotation($0) }
    }
  }
}

private struct EnginePoint {
  let x: CGFloat
  let y: CGFloat
}

private struct EngineRect {
  let left: CGFloat
  let top: CGFloat
  let right: CGFloat
  let bottom: CGFloat
}

private struct EngineAnnotation {
  let id: String
  let page: Int
  let type: String
  let text: String?
  let colorHex: String?
  let opacity: CGFloat?
  let rect: EngineRect?
  let points: [EnginePoint]
  let customData: [String: Any]
}

private enum AnnotationMapper {
  static let managedPrefix = "native_arabic_pdf:"

  static func fromChannelMap(_ map: [String: Any]) -> EngineAnnotation? {
    let id = (map["id"] as? String) ?? UUID().uuidString
    let page = map["page"] as? Int ?? 0
    let type = (map["type"] as? String) ?? "note"
    let text = map["text"] as? String
    let colorHex = map["colorHex"] as? String
    let opacity = (map["opacity"] as? NSNumber).map { CGFloat($0.doubleValue) }

    var rect: EngineRect?
    if let rawRect = map["rect"] as? [String: Any] {
      rect = EngineRect(
        left: clamp((rawRect["left"] as? NSNumber)?.doubleValue ?? 0),
        top: clamp((rawRect["top"] as? NSNumber)?.doubleValue ?? 0),
        right: clamp((rawRect["right"] as? NSNumber)?.doubleValue ?? 0),
        bottom: clamp((rawRect["bottom"] as? NSNumber)?.doubleValue ?? 0)
      )
    }

    let points: [EnginePoint] = (map["points"] as? [[String: Any]] ?? []).compactMap { point in
      guard let x = (point["x"] as? NSNumber)?.doubleValue,
            let y = (point["y"] as? NSNumber)?.doubleValue else {
        return nil
      }
      return EnginePoint(x: clamp(x), y: clamp(y))
    }

    let customData = map["customData"] as? [String: Any] ?? [:]

    return EngineAnnotation(
      id: id,
      page: max(0, page),
      type: type,
      text: text,
      colorHex: colorHex,
      opacity: opacity,
      rect: rect,
      points: points,
      customData: customData)
  }

  static func toPdfAnnotation(_ annotation: EngineAnnotation, pageBounds: CGRect) -> PDFAnnotation? {
    let rect = annotation.rect.map { normalizedRectToPageRect($0, pageBounds: pageBounds) }
      ?? CGRect(x: pageBounds.minX + 24, y: pageBounds.minY + 24, width: 120, height: 40)

    let subtype: PDFAnnotationSubtype
    switch annotation.type {
    case "highlight": subtype = .highlight
    case "underline": subtype = .underline
    case "strikeout": subtype = .strikeOut
    case "freeText": subtype = .freeText
    case "ink": subtype = .ink
    case "shape": subtype = .square
    default: subtype = .text
    }

    let pdfAnnotation = PDFAnnotation(bounds: rect, forType: subtype, withProperties: nil)
    pdfAnnotation.userName = managedPrefix + annotation.id
    if let text = annotation.text {
      pdfAnnotation.contents = text
    }

    let alpha = annotation.opacity ?? 1
    let color = UIColor(hex: annotation.colorHex ?? "#F59E0B", alpha: alpha)
    pdfAnnotation.color = color

    if subtype == .ink, annotation.points.count >= 2 {
      let path = UIBezierPath()
      let first = annotation.points[0]
      path.move(to: CGPoint(x: first.x * pageBounds.width, y: first.y * pageBounds.height))
      annotation.points.dropFirst().forEach { point in
        path.addLine(to: CGPoint(x: point.x * pageBounds.width, y: point.y * pageBounds.height))
      }
      pdfAnnotation.add(path)
    }

    return pdfAnnotation
  }

  private static func normalizedRectToPageRect(_ rect: EngineRect, pageBounds: CGRect) -> CGRect {
    let x = pageBounds.minX + rect.left * pageBounds.width
    let y = pageBounds.minY + rect.top * pageBounds.height
    let width = max(1, (rect.right - rect.left) * pageBounds.width)
    let height = max(1, (rect.bottom - rect.top) * pageBounds.height)
    return CGRect(x: x, y: y, width: width, height: height)
  }

  private static func clamp(_ value: Double) -> CGFloat {
    CGFloat(max(0, min(1, value)))
  }
}

private extension UIColor {
  convenience init(hex: String, alpha: CGFloat) {
    let sanitized = hex.replacingOccurrences(of: "#", with: "")
    let value = UInt64(sanitized, radix: 16) ?? 0xF59E0B

    let r = CGFloat((value >> 16) & 0xFF) / 255
    let g = CGFloat((value >> 8) & 0xFF) / 255
    let b = CGFloat(value & 0xFF) / 255

    self.init(red: r, green: g, blue: b, alpha: alpha)
  }
}
