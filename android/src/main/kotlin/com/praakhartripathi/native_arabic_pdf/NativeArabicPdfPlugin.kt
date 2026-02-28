package com.praakhartripathi.native_arabic_pdf

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import android.view.GestureDetector
import android.view.MotionEvent
import android.view.View
import android.widget.FrameLayout
import android.widget.ImageView
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.File
import java.lang.ref.WeakReference
import java.util.UUID

class NativeArabicPdfPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private lateinit var methodChannel: MethodChannel
    private lateinit var eventChannel: EventChannel

    private var eventSink: EventChannel.EventSink? = null

    private val sessions = mutableMapOf<String, DocumentSession>()
    private val activeViews = mutableMapOf<String, WeakReference<NativePdfPlatformView>>()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel = MethodChannel(binding.binaryMessenger, METHOD_CHANNEL)
        eventChannel = EventChannel(binding.binaryMessenger, EVENT_CHANNEL)
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)

        binding.platformViewRegistry.registerViewFactory(
            VIEW_TYPE,
            NativePdfViewFactory(this),
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        eventSink = null
        activeViews.clear()
        sessions.clear()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "openDocument" -> {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
                val documentId = args.string("documentId") ?: return result.error("bad_args", "Missing documentId", null)
                val source = args.string("source") ?: return result.error("bad_args", "Missing source", null)
                val settings = args.map("settings") ?: emptyMap<String, Any?>()
                val annotations = AnnotationMapper.fromList(args.list("annotations"))

                sessions[documentId] = DocumentSession(
                    documentId = documentId,
                    source = source,
                    settings = settings,
                    annotations = annotations.toMutableList(),
                )

                activeViews[documentId]?.get()?.open(source, annotations)
                result.success(null)
            }

            "setAnnotations" -> {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
                val documentId = args.string("documentId") ?: return result.error("bad_args", "Missing documentId", null)
                val annotations = AnnotationMapper.fromList(args.list("annotations"))

                val session = sessions.getOrPut(documentId) {
                    DocumentSession(documentId, "", emptyMap(), mutableListOf())
                }
                session.annotations.clear()
                session.annotations.addAll(annotations)
                activeViews[documentId]?.get()?.setAnnotations(session.annotations)
                emitAnnotationsChanged(documentId)
                result.success(null)
            }

            "getAnnotations" -> {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
                val documentId = args.string("documentId") ?: return result.error("bad_args", "Missing documentId", null)
                val response = sessions[documentId]?.annotations?.map { AnnotationMapper.toChannelMap(it) } ?: emptyList<Map<String, Any?>>()
                result.success(response)
            }

            "addAnnotation" -> {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
                val documentId = args.string("documentId") ?: return result.error("bad_args", "Missing documentId", null)
                val item = args.map("annotation") ?: return result.error("bad_args", "Missing annotation", null)
                val annotation = AnnotationMapper.fromMap(item)

                val session = sessions.getOrPut(documentId) {
                    DocumentSession(documentId, "", emptyMap(), mutableListOf())
                }
                session.annotations.removeAll { it.id == annotation.id }
                session.annotations.add(annotation)
                activeViews[documentId]?.get()?.setAnnotations(session.annotations)
                emitAnnotationsChanged(documentId)
                result.success(null)
            }

            "removeAnnotation" -> {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
                val documentId = args.string("documentId") ?: return result.error("bad_args", "Missing documentId", null)
                val annotationId = args.string("annotationId") ?: return result.error("bad_args", "Missing annotationId", null)

                val session = sessions.getOrPut(documentId) {
                    DocumentSession(documentId, "", emptyMap(), mutableListOf())
                }
                session.annotations.removeAll { it.id == annotationId }
                activeViews[documentId]?.get()?.setAnnotations(session.annotations)
                emitAnnotationsChanged(documentId)
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    fun attachView(documentId: String, view: NativePdfPlatformView) {
        activeViews[documentId] = WeakReference(view)
        sessions[documentId]?.let { session ->
            if (session.source.isNotBlank()) {
                view.open(session.source, session.annotations)
            }
        }
    }

    fun detachView(documentId: String) {
        activeViews.remove(documentId)
    }

    fun onUserAddedAnnotation(documentId: String, annotation: EngineAnnotation) {
        val session = sessions.getOrPut(documentId) {
            DocumentSession(documentId, "", emptyMap(), mutableListOf())
        }
        session.annotations.add(annotation)
        emitAnnotationsChanged(documentId)
    }

    private fun emitAnnotationsChanged(documentId: String) {
        val items = sessions[documentId]?.annotations?.map { AnnotationMapper.toChannelMap(it) } ?: emptyList<Map<String, Any?>>()
        eventSink?.success(
            mapOf(
                "type" to "annotationsChanged",
                "documentId" to documentId,
                "annotations" to items,
            ),
        )
    }

    companion object {
        private const val METHOD_CHANNEL = "native_arabic_pdf/methods"
        private const val EVENT_CHANNEL = "native_arabic_pdf/events"
        private const val VIEW_TYPE = "native_arabic_pdf/view"
    }
}

private data class DocumentSession(
    val documentId: String,
    var source: String,
    var settings: Map<String, Any?>,
    val annotations: MutableList<EngineAnnotation>,
)

class NativePdfViewFactory(
    private val plugin: NativeArabicPdfPlugin,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val params = (args as? Map<*, *>) ?: emptyMap<String, Any?>()
        return NativePdfPlatformView(context, params, plugin)
    }
}

class NativePdfPlatformView(
    private val context: Context,
    private val params: Map<*, *>,
    private val plugin: NativeArabicPdfPlugin,
) : PlatformView {
    private val container = FrameLayout(context)
    private val imageView = ImageView(context)
    private val overlay = AnnotationOverlayView(context)

    private var renderer: PdfRenderer? = null
    private var descriptor: ParcelFileDescriptor? = null
    private var pageIndex: Int = 0
    private var bitmap: Bitmap? = null

    private val documentId: String = params.string("documentId") ?: UUID.randomUUID().toString()

    init {
        imageView.scaleType = ImageView.ScaleType.FIT_CENTER
        container.addView(
            imageView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )
        container.addView(
            overlay,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )

        overlay.setOnLongPressListener { xNorm, yNorm ->
            val note = EngineAnnotation(
                id = UUID.randomUUID().toString(),
                page = pageIndex,
                type = "note",
                text = "Note",
                rect = EngineRect(
                    left = xNorm,
                    top = yNorm,
                    right = (xNorm + 0.12f).coerceAtMost(0.98f),
                    bottom = (yNorm + 0.08f).coerceAtMost(0.98f),
                ),
                colorHex = "#F59E0B",
                opacity = 1.0,
                points = emptyList(),
                customData = emptyMap(),
            )
            val list = overlay.annotations.toMutableList()
            list.add(note)
            overlay.setAnnotations(list)
            plugin.onUserAddedAnnotation(documentId, note)
        }

        plugin.attachView(documentId, this)

        val initialSource = params.string("source")
        val initialAnnotations = AnnotationMapper.fromList(params.list("annotations"))
        if (!initialSource.isNullOrBlank()) {
            open(initialSource, initialAnnotations)
        }
    }

    override fun getView(): View = container

    override fun dispose() {
        plugin.detachView(documentId)
        bitmap?.recycle()
        bitmap = null
        renderer?.close()
        descriptor?.close()
    }

    fun open(source: String, annotations: List<EngineAnnotation>) {
        closeDocument()
        val path = source.removePrefix("file://")
        val file = File(path)
        if (!file.exists()) {
            overlay.setAnnotations(annotations)
            return
        }

        descriptor = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
        renderer = PdfRenderer(descriptor!!)
        pageIndex = 0
        renderCurrentPage()
        overlay.setAnnotations(annotations)
    }

    fun setAnnotations(annotations: List<EngineAnnotation>) {
        overlay.setAnnotations(annotations)
    }

    private fun renderCurrentPage() {
        val pdf = renderer ?: return
        if (pdf.pageCount <= 0) return

        val page = pdf.openPage(pageIndex)
        val width = page.width.coerceAtLeast(1)
        val height = page.height.coerceAtLeast(1)

        bitmap?.recycle()
        bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        page.render(bitmap!!, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
        page.close()

        imageView.setImageBitmap(bitmap)
    }

    private fun closeDocument() {
        bitmap?.recycle()
        bitmap = null
        renderer?.close()
        descriptor?.close()
        renderer = null
        descriptor = null
    }
}

private class AnnotationOverlayView(context: Context) : View(context) {
    private val highlightPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.FILL
        color = Color.argb(80, 255, 235, 59)
    }
    private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = 3f
        color = Color.parseColor("#EAB308")
    }
    private val notePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.FILL
        color = Color.parseColor("#F59E0B")
    }
    private val inkPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = 4f
        color = Color.parseColor("#3B82F6")
    }

    var annotations: List<EngineAnnotation> = emptyList()
        private set

    private var onLongPress: ((Float, Float) -> Unit)? = null

    private val gestureDetector = GestureDetector(
        context,
        object : GestureDetector.SimpleOnGestureListener() {
            override fun onLongPress(e: MotionEvent) {
                val widthSafe = width.coerceAtLeast(1).toFloat()
                val heightSafe = height.coerceAtLeast(1).toFloat()
                val xNorm = (e.x / widthSafe).coerceIn(0f, 1f)
                val yNorm = (e.y / heightSafe).coerceIn(0f, 1f)
                onLongPress?.invoke(xNorm, yNorm)
            }

            override fun onDown(e: MotionEvent): Boolean = true
        },
    )

    fun setOnLongPressListener(listener: (Float, Float) -> Unit) {
        onLongPress = listener
    }

    fun setAnnotations(items: List<EngineAnnotation>) {
        annotations = items
        invalidate()
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        return gestureDetector.onTouchEvent(event) || super.onTouchEvent(event)
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val w = width.toFloat().coerceAtLeast(1f)
        val h = height.toFloat().coerceAtLeast(1f)

        annotations.forEach { ann ->
            when (ann.type) {
                "highlight" -> {
                    val rect = ann.rect ?: return@forEach
                    canvas.drawRect(rect.toRectF(w, h), highlightPaint)
                }

                "note" -> {
                    val rect = ann.rect ?: return@forEach
                    canvas.drawRoundRect(rect.toRectF(w, h), 12f, 12f, notePaint)
                }

                "underline", "strikeout", "shape" -> {
                    val rect = ann.rect ?: return@forEach
                    canvas.drawRect(rect.toRectF(w, h), strokePaint)
                }

                "ink" -> {
                    if (ann.points.size < 2) return@forEach
                    val path = Path()
                    val start = ann.points.first()
                    path.moveTo(start.x * w, start.y * h)
                    ann.points.drop(1).forEach { p -> path.lineTo(p.x * w, p.y * h) }
                    canvas.drawPath(path, inkPaint)
                }
            }
        }
    }
}

data class EngineAnnotation(
    val id: String,
    val page: Int,
    val type: String,
    val text: String?,
    val rect: EngineRect?,
    val colorHex: String?,
    val opacity: Double?,
    val points: List<EnginePoint>,
    val customData: Map<String, Any?>,
)

data class EngineRect(
    val left: Float,
    val top: Float,
    val right: Float,
    val bottom: Float,
) {
    fun toRectF(viewWidth: Float, viewHeight: Float): RectF {
        return RectF(left * viewWidth, top * viewHeight, right * viewWidth, bottom * viewHeight)
    }
}

data class EnginePoint(
    val x: Float,
    val y: Float,
)

private object AnnotationMapper {
    fun fromList(input: List<Map<String, Any?>>): List<EngineAnnotation> {
        return input.map(::fromMap)
    }

    fun fromMap(map: Map<String, Any?>): EngineAnnotation {
        val rectMap = map["rect"] as? Map<*, *>
        val points = ((map["points"] as? List<*>) ?: emptyList<Any?>()).mapNotNull { item ->
            val point = item as? Map<*, *> ?: return@mapNotNull null
            val x = (point["x"] as? Number)?.toFloat() ?: return@mapNotNull null
            val y = (point["y"] as? Number)?.toFloat() ?: return@mapNotNull null
            EnginePoint(x, y)
        }

        return EngineAnnotation(
            id = map["id"]?.toString() ?: UUID.randomUUID().toString(),
            page = (map["page"] as? Number)?.toInt() ?: 0,
            type = map["type"]?.toString() ?: "note",
            text = map["text"]?.toString(),
            rect = if (rectMap == null) {
                null
            } else {
                EngineRect(
                    left = ((rectMap["left"] as? Number)?.toFloat() ?: 0f).coerceIn(0f, 1f),
                    top = ((rectMap["top"] as? Number)?.toFloat() ?: 0f).coerceIn(0f, 1f),
                    right = ((rectMap["right"] as? Number)?.toFloat() ?: 0f).coerceIn(0f, 1f),
                    bottom = ((rectMap["bottom"] as? Number)?.toFloat() ?: 0f).coerceIn(0f, 1f),
                )
            },
            colorHex = map["colorHex"]?.toString(),
            opacity = (map["opacity"] as? Number)?.toDouble(),
            points = points,
            customData = (map["customData"] as? Map<*, *>)?.entries?.associate { it.key.toString() to it.value } ?: emptyMap(),
        )
    }

    fun toChannelMap(annotation: EngineAnnotation): Map<String, Any?> {
        return mapOf(
            "id" to annotation.id,
            "page" to annotation.page,
            "type" to annotation.type,
            "text" to annotation.text,
            "rect" to annotation.rect?.let {
                mapOf(
                    "left" to it.left,
                    "top" to it.top,
                    "right" to it.right,
                    "bottom" to it.bottom,
                )
            },
            "colorHex" to annotation.colorHex,
            "opacity" to annotation.opacity,
            "points" to annotation.points.map { p -> mapOf("x" to p.x, "y" to p.y) },
            "customData" to annotation.customData,
        )
    }
}

private fun Map<*, *>.string(key: String): String? = this[key] as? String

private fun Map<*, *>.map(key: String): Map<String, Any?>? {
    val value = this[key] as? Map<*, *> ?: return null
    return value.entries.associate { it.key.toString() to it.value }
}

private fun Map<*, *>.list(key: String): List<Map<String, Any?>> {
    val value = this[key] as? List<*> ?: return emptyList()
    return value.mapNotNull { row ->
        val map = row as? Map<*, *> ?: return@mapNotNull null
        map.entries.associate { it.key.toString() to it.value }
    }
}
