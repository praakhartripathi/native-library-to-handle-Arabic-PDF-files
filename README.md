# native_arabic_pdf

Flutter bridge for native PDF rendering with Arabic/RTL support and full annotation round-trip.

## What this package gives you

1. Flutter-side API (`ArabicPdfView`, `ArabicPdfController`, models, settings)
2. Annotation serialization/deserialization for save/restore
3. Channel contract for native Android/iOS implementation

This repository currently contains the Flutter layer and contract. You still need to implement native view + channel handlers in Android (Kotlin) and iOS (Swift).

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

## Android (Kotlin) stub

Add this in your host app and connect your PDF SDK (PDFium, PSPDFKit, etc.) inside `NativePdfPlatformView`.

```kotlin
package com.example.myapp

import android.content.Context
import android.view.View
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import io.flutter.plugin.common.StandardMessageCodec

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        NativeArabicPdfBridge.register(flutterEngine)
    }
}

object NativeArabicPdfBridge {
    private const val METHOD_CH = "native_arabic_pdf/methods"
    private const val EVENT_CH = "native_arabic_pdf/events"
    private const val VIEW_TYPE = "native_arabic_pdf/view"

    private val annotationsByDoc = mutableMapOf<String, MutableList<Map<String, Any?>>>()
    private var eventSink: EventChannel.EventSink? = null

    fun register(flutterEngine: FlutterEngine) {
        val messenger: BinaryMessenger = flutterEngine.dartExecutor.binaryMessenger
        flutterEngine
            .platformViewsController
            .registry
            .registerViewFactory(VIEW_TYPE, NativePdfViewFactory())

        EventChannel(messenger, EVENT_CH).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { eventSink = events }
            override fun onCancel(arguments: Any?) { eventSink = null }
        })

        MethodChannel(messenger, METHOD_CH).setMethodCallHandler { call: MethodCall, result: MethodChannel.Result ->
            when (call.method) {
                "openDocument" -> {
                    val docId = call.argument<String>("documentId")!!
                    val ann = (call.argument<List<Map<String, Any?>>>("annotations") ?: emptyList()).toMutableList()
                    annotationsByDoc[docId] = ann
                    result.success(null)
                }
                "setAnnotations" -> {
                    val docId = call.argument<String>("documentId")!!
                    val ann = (call.argument<List<Map<String, Any?>>>("annotations") ?: emptyList()).toMutableList()
                    annotationsByDoc[docId] = ann
                    emitAnnotationChanged(docId)
                    result.success(null)
                }
                "getAnnotations" -> {
                    val docId = call.argument<String>("documentId")!!
                    result.success(annotationsByDoc[docId] ?: emptyList<Map<String, Any?>>())
                }
                "addAnnotation" -> {
                    val docId = call.argument<String>("documentId")!!
                    val item = call.argument<Map<String, Any?>>("annotation")
                    val list = annotationsByDoc.getOrPut(docId) { mutableListOf() }
                    if (item != null) list.add(item)
                    emitAnnotationChanged(docId)
                    result.success(null)
                }
                "removeAnnotation" -> {
                    val docId = call.argument<String>("documentId")!!
                    val annotationId = call.argument<String>("annotationId")
                    val list = annotationsByDoc.getOrPut(docId) { mutableListOf() }
                    list.removeAll { it["id"] == annotationId }
                    emitAnnotationChanged(docId)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun emitAnnotationChanged(documentId: String) {
        val payload = mapOf(
            "type" to "annotationsChanged",
            "documentId" to documentId,
            "annotations" to (annotationsByDoc[documentId] ?: emptyList<Map<String, Any?>>())
        )
        eventSink?.success(payload)
    }
}

class NativePdfViewFactory : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        return NativePdfPlatformView(context, args as? Map<String, Any?> ?: emptyMap())
    }
}

class NativePdfPlatformView(
    context: Context,
    params: Map<String, Any?>
) : PlatformView {
    private val view: View = View(context) // Replace with real native PDF view
    override fun getView(): View = view
    override fun dispose() {}
}
```

## iOS (Swift) stub

In your iOS runner target, register channels and platform view. Replace placeholder `UIView()` with your real PDF view (`PDFView`, PSPDFKit view, etc.).

```swift
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let controller = window?.rootViewController as! FlutterViewController
    NativeArabicPdfBridge.register(
      messenger: controller.binaryMessenger,
      registrar: registrar(forPlugin: "NativeArabicPdfBridge")
    )
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

final class NativeArabicPdfBridge: NSObject, FlutterStreamHandler {
  static let methodChannelName = "native_arabic_pdf/methods"
  static let eventChannelName = "native_arabic_pdf/events"
  static let viewType = "native_arabic_pdf/view"

  private var eventSink: FlutterEventSink?
  private var annotationsByDoc: [String: [[String: Any]]] = [:]

  static func register(messenger: FlutterBinaryMessenger, registrar: FlutterPluginRegistrar?) {
    let bridge = NativeArabicPdfBridge()

    let method = FlutterMethodChannel(name: methodChannelName, binaryMessenger: messenger)
    let event = FlutterEventChannel(name: eventChannelName, binaryMessenger: messenger)
    event.setStreamHandler(bridge)

    let factory = NativePdfViewFactory()
    registrar?.register(factory, withId: viewType)

    method.setMethodCallHandler { call, result in
      switch call.method {
      case "openDocument":
        guard let args = call.arguments as? [String: Any],
              let docId = args["documentId"] as? String else {
          result(FlutterError(code: "bad_args", message: "Missing documentId", details: nil))
          return
        }
        let ann = args["annotations"] as? [[String: Any]] ?? []
        bridge.annotationsByDoc[docId] = ann
        result(nil)
      case "setAnnotations":
        guard let args = call.arguments as? [String: Any],
              let docId = args["documentId"] as? String else {
          result(FlutterError(code: "bad_args", message: "Missing documentId", details: nil))
          return
        }
        bridge.annotationsByDoc[docId] = args["annotations"] as? [[String: Any]] ?? []
        bridge.emit(documentId: docId)
        result(nil)
      case "getAnnotations":
        guard let args = call.arguments as? [String: Any],
              let docId = args["documentId"] as? String else {
          result([])
          return
        }
        result(bridge.annotationsByDoc[docId] ?? [])
      case "addAnnotation":
        guard let args = call.arguments as? [String: Any],
              let docId = args["documentId"] as? String else {
          result(nil)
          return
        }
        var list = bridge.annotationsByDoc[docId] ?? []
        if let item = args["annotation"] as? [String: Any] { list.append(item) }
        bridge.annotationsByDoc[docId] = list
        bridge.emit(documentId: docId)
        result(nil)
      case "removeAnnotation":
        guard let args = call.arguments as? [String: Any],
              let docId = args["documentId"] as? String,
              let annotationId = args["annotationId"] as? String else {
          result(nil)
          return
        }
        var list = bridge.annotationsByDoc[docId] ?? []
        list.removeAll { ($0["id"] as? String) == annotationId }
        bridge.annotationsByDoc[docId] = list
        bridge.emit(documentId: docId)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    eventSink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  private func emit(documentId: String) {
    let payload: [String: Any] = [
      "type": "annotationsChanged",
      "documentId": documentId,
      "annotations": annotationsByDoc[documentId] ?? []
    ]
    eventSink?(payload)
  }
}

final class NativePdfViewFactory: NSObject, FlutterPlatformViewFactory {
  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    NativePdfPlatformView(frame: frame, args: args as? [String: Any] ?? [:])
  }
}

final class NativePdfPlatformView: NSObject, FlutterPlatformView {
  private let container: UIView

  init(frame: CGRect, args: [String: Any]) {
    container = UIView(frame: frame) // Replace with real native PDF view
    super.init()
  }

  func view() -> UIView { container }
}
```

## End-to-end flow for other developers

1. Open PDF in Flutter with `initialAnnotations` loaded from your DB/API.
2. Native layer draws PDF and existing annotations.
3. User adds/edits/removes highlight or notes.
4. Native emits `annotationsChanged` event.
5. Flutter callback receives updated list and persists it.
6. On next open, pass the saved list again through `initialAnnotations`.

## Next implementation step

Replace the placeholder native view with your actual PDF engine and map engine annotation format to/from the `PdfAnnotation` JSON shape used in this package.
