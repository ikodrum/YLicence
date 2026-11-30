package com.fouassi.ylicence

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.util.Size
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.activity.ComponentActivity
import androidx.annotation.OptIn
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.ExperimentalGetImage
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import com.google.mlkit.vision.barcode.BarcodeScanner
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.Text
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.TextRecognizer
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import java.util.Locale
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

class ScannerActivity : ComponentActivity() {
    companion object {
        const val EXTRA_TITLE = "scan_title"
        const val EXTRA_MODE = "scan_mode"
        const val EXTRA_RESULT_VALUE = "scan_result_value"
        private const val REQ_CAMERA = 5301

        private val HYPHEN_KEY_REGEX =
            Regex("""[A-Z0-9]{4,6}(?:-[A-Z0-9]{4,6}){2,6}""")
        private val SPACED_KEY_REGEX =
            Regex("""\b([A-Z0-9]{4,5}(?:\s+[A-Z0-9]{4,5}){3,5})\b""")
        private val LABEL_VALUE_REGEX =
            Regex(
                """(?:KEY|CL[EÉ]|LICENSE|LICENCE|SERIAL|S/N|SN|CODE|INV)\s*[:#-]?\s*([A-Z0-9-]{6,})""",
                RegexOption.IGNORE_CASE,
            )
    }

    private data class Candidate(
        val value: String,
        val label: String,
        val isKeyMatch: Boolean,
    )

    private lateinit var previewView: PreviewView
    private lateinit var statusText: TextView
    private lateinit var ocrScroll: ScrollView
    private lateinit var ocrList: LinearLayout
    private lateinit var btnBarcode: Button
    private lateinit var btnOcr: Button
    private lateinit var btnFreeze: Button
    private lateinit var btnCapture: Button
    private lateinit var btnTorch: Button
    private lateinit var btnZoom: Button

    private lateinit var cameraExecutor: ExecutorService
    private var barcodeScanner: BarcodeScanner? = null
    private var textRecognizer: TextRecognizer? = null
    private var imageCapture: ImageCapture? = null

    private var camera: Camera? = null
    private var torchOn = false
    private var zoom2x = false
    private var scanMode = "barcode" // "barcode" | "ocr"
    private var ocrFrozen = false
    private var completed = false
    private var lastAnalyzedAtMs = 0L
    private var lastCandidates: List<Candidate> = emptyList()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        scanMode = intent?.getStringExtra(EXTRA_MODE) ?: "barcode"
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "Scanner"

        cameraExecutor = Executors.newSingleThreadExecutor()
        buildUi(title)
        updateModeButtons()

        try {
            barcodeScanner = BarcodeScanning.getClient()
            textRecognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
        } catch (t: Throwable) {
            statusText.text = "Erreur scanner : ${t.localizedMessage ?: t.javaClass.simpleName}"
        }

        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            startCamera()
        } else {
            requestPermissions(arrayOf(Manifest.permission.CAMERA), REQ_CAMERA)
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        cameraExecutor.shutdown()
        try {
            barcodeScanner?.close()
            textRecognizer?.close()
        } catch (_: Throwable) {
        }
    }

    @Suppress("DEPRECATION")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_CAMERA) {
            if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                startCamera()
            } else {
                setResult(Activity.RESULT_CANCELED)
                finish()
            }
        }
    }

    private fun dp(v: Int): Int =
        TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            v.toFloat(),
            resources.displayMetrics,
        ).toInt()

    private fun pillBackground(colorHex: Int, radiusDp: Int = 12): GradientDrawable =
        GradientDrawable().apply {
            setColor(colorHex)
            cornerRadius = dp(radiusDp).toFloat()
        }

    @SuppressLint("ClickableViewAccessibility")
    private fun buildUi(title: String) {
        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.BLACK)
        }

        previewView = PreviewView(this).apply {
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
            )
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            setOnTouchListener { _, event ->
                if (event.action == MotionEvent.ACTION_UP) {
                    focusAtPoint(event.x, event.y)
                }
                true
            }
        }
        root.addView(previewView)

        val reticle = View(this).apply {
            background = GradientDrawable().apply {
                setColor(Color.TRANSPARENT)
                setStroke(dp(2), Color.parseColor("#99FFFFFF"))
                cornerRadius = dp(16).toFloat()
            }
        }
        val reticleLp = FrameLayout.LayoutParams(dp(300), dp(140)).apply {
            gravity = Gravity.CENTER
            bottomMargin = dp(65)
        }
        root.addView(reticle, reticleLp)

        // Top bar
        val topBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(36), dp(12), dp(12))
            setBackgroundColor(Color.parseColor("#990F172A"))
        }
        val btnClose = Button(this).apply {
            text = "✕"
            setTextColor(Color.WHITE)
            background = pillBackground(Color.parseColor("#33FFFFFF"), 20)
            setOnClickListener {
                setResult(Activity.RESULT_CANCELED)
                finish()
            }
        }
        val titleView = TextView(this).apply {
            text = title
            setTextColor(Color.WHITE)
            textSize = 16f
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(10), 0, dp(8), 0)
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        btnZoom = Button(this).apply {
            text = "1x"
            setTextColor(Color.WHITE)
            isAllCaps = false
            background = pillBackground(Color.parseColor("#33FFFFFF"), 20)
            setOnClickListener {
                zoom2x = !zoom2x
                applyZoom()
                text = if (zoom2x) "2x" else "1x"
                background = pillBackground(
                    Color.parseColor(if (zoom2x) "#FF4F46E5" else "#33FFFFFF"),
                    20,
                )
            }
        }
        btnTorch = Button(this).apply {
            text = "Flash"
            setTextColor(Color.WHITE)
            isAllCaps = false
            background = pillBackground(Color.parseColor("#33FFFFFF"), 20)
            setOnClickListener {
                torchOn = !torchOn
                camera?.cameraControl?.enableTorch(torchOn)
                background = pillBackground(
                    Color.parseColor(if (torchOn) "#FF4F46E5" else "#33FFFFFF"),
                    20,
                )
            }
        }
        topBar.addView(btnClose, LinearLayout.LayoutParams(dp(42), dp(38)))
        topBar.addView(titleView)
        topBar.addView(btnZoom, LinearLayout.LayoutParams(dp(50), dp(38)).apply { rightMargin = dp(6) })
        topBar.addView(btnTorch, LinearLayout.LayoutParams(dp(66), dp(38)))
        root.addView(
            topBar,
            FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
                Gravity.TOP,
            ),
        )

        // Bottom panel
        val bottomPanel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), dp(12), dp(14), dp(22))
            setBackgroundColor(Color.parseColor("#D90F172A"))
        }

        statusText = TextView(this).apply {
            setTextColor(Color.parseColor("#E2E8F0"))
            textSize = 12.5f
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(8))
        }
        bottomPanel.addView(statusText)

        ocrList = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        ocrScroll = ScrollView(this).apply {
            visibility = View.GONE
            addView(ocrList)
        }
        bottomPanel.addView(
            ocrScroll,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(165)),
        )

        val ocrActionRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(6), 0, dp(4))
        }
        btnCapture = Button(this).apply {
            text = "Capturer HD"
            setTextColor(Color.WHITE)
            textSize = 12.5f
            isAllCaps = false
            background = pillBackground(Color.parseColor("#FF059669"), 12)
            setOnClickListener { captureHighResOcr() }
        }
        btnFreeze = Button(this).apply {
            text = "Figer"
            setTextColor(Color.WHITE)
            textSize = 12.5f
            isAllCaps = false
            setOnClickListener {
                ocrFrozen = !ocrFrozen
                updateModeButtons()
            }
        }
        ocrActionRow.addView(btnCapture, LinearLayout.LayoutParams(0, dp(40), 1f).apply { rightMargin = dp(6) })
        ocrActionRow.addView(btnFreeze, LinearLayout.LayoutParams(dp(105), dp(40)).apply { leftMargin = dp(6) })
        bottomPanel.addView(ocrActionRow)

        val controlsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(6), 0, 0)
        }
        btnBarcode = Button(this).apply {
            text = "Code-barres / QR"
            setTextColor(Color.WHITE)
            textSize = 12.5f
            isAllCaps = false
            setOnClickListener {
                scanMode = "barcode"
                ocrFrozen = false
                updateModeButtons()
            }
        }
        btnOcr = Button(this).apply {
            text = "Texte / Clé (OCR)"
            setTextColor(Color.WHITE)
            textSize = 12.5f
            isAllCaps = false
            setOnClickListener {
                scanMode = "ocr"
                ocrFrozen = false
                updateModeButtons()
            }
        }

        val btnLp1 = LinearLayout.LayoutParams(0, dp(42), 1f).apply { rightMargin = dp(6) }
        val btnLp2 = LinearLayout.LayoutParams(0, dp(42), 1f).apply { leftMargin = dp(6) }
        controlsRow.addView(btnBarcode, btnLp1)
        controlsRow.addView(btnOcr, btnLp2)
        bottomPanel.addView(controlsRow)

        root.addView(
            bottomPanel,
            FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM,
            ),
        )

        setContentView(root)
    }

    private fun updateModeButtons() {
        val isBarcode = scanMode == "barcode"
        btnBarcode.background = pillBackground(
            Color.parseColor(if (isBarcode) "#FF4F46E5" else "#334155"),
            12,
        )
        btnOcr.background = pillBackground(
            Color.parseColor(if (!isBarcode) "#FF4F46E5" else "#334155"),
            12,
        )
        btnCapture.visibility = if (isBarcode) View.GONE else View.VISIBLE
        btnFreeze.visibility = if (isBarcode) View.GONE else View.VISIBLE
        btnFreeze.text = if (ocrFrozen) "Reprendre" else "Figer"
        btnFreeze.background = pillBackground(
            Color.parseColor(if (ocrFrozen) "#FFD97706" else "#334155"),
            12,
        )
        ocrScroll.visibility = if (isBarcode) View.GONE else View.VISIBLE
        statusText.text = if (isBarcode) {
            "Placez le QR code ou code-barres dans le cadre"
        } else {
            "Visez la clé (touchez l'écran pour la mise au point ou Capturer HD)"
        }
    }

    private fun applyZoom() {
        val cam = camera ?: return
        val maxZoom = cam.cameraInfo.zoomState.value?.maxZoomRatio ?: 2f
        val target = if (zoom2x) minOf(2.0f, maxZoom) else 1.0f
        cam.cameraControl.setZoomRatio(target)
    }

    private fun focusAtPoint(x: Float, y: Float) {
        val cam = camera ?: return
        try {
            val point = previewView.meteringPointFactory.createPoint(x, y)
            val action = FocusMeteringAction.Builder(point, FocusMeteringAction.FLAG_AF)
                .setAutoCancelDuration(3, TimeUnit.SECONDS)
                .build()
            cam.cameraControl.startFocusAndMetering(action)
        } catch (_: Throwable) {
        }
    }

    private fun returnResult(value: String) {
        if (completed) return
        val clean = value.trim()
        if (clean.isEmpty()) return
        completed = true
        val data = Intent().putExtra(EXTRA_RESULT_VALUE, clean)
        setResult(Activity.RESULT_OK, data)
        finish()
    }

    private fun startCamera() {
        val cameraProviderFuture = ProcessCameraProvider.getInstance(this)
        cameraProviderFuture.addListener({
            try {
                val cameraProvider = cameraProviderFuture.get()
                val resSelector = ResolutionSelector.Builder()
                    .setResolutionStrategy(
                        ResolutionStrategy(
                            Size(1920, 1080),
                            ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                        ),
                    )
                    .build()

                val preview = Preview.Builder()
                    .setResolutionSelector(resSelector)
                    .build()
                    .also { it.surfaceProvider = previewView.surfaceProvider }

                imageCapture = ImageCapture.Builder()
                    .setCaptureMode(ImageCapture.CAPTURE_MODE_MAXIMIZE_QUALITY)
                    .build()

                val analysis = ImageAnalysis.Builder()
                    .setResolutionSelector(resSelector)
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                    .build()
                analysis.setAnalyzer(cameraExecutor) { imageProxy ->
                    analyzeFrame(imageProxy)
                }

                cameraProvider.unbindAll()
                camera = cameraProvider.bindToLifecycle(
                    this,
                    CameraSelector.DEFAULT_BACK_CAMERA,
                    preview,
                    imageCapture,
                    analysis,
                )
                applyZoom()
                previewView.post {
                    focusAtPoint(previewView.width / 2f, previewView.height / 2f)
                }
            } catch (t: Throwable) {
                statusText.text = "Caméra indisponible : ${t.localizedMessage ?: t.javaClass.simpleName}"
            }
        }, ContextCompat.getMainExecutor(this))
    }

    private fun captureHighResOcr() {
        val cap = imageCapture ?: return
        statusText.text = "Analyse haute définition en cours..."
        cap.takePicture(
            cameraExecutor,
            object : ImageCapture.OnImageCapturedCallback() {
                @OptIn(ExperimentalGetImage::class)
                override fun onCaptureSuccess(imageProxy: ImageProxy) {
                    val mediaImage = imageProxy.image
                    if (mediaImage == null) {
                        imageProxy.close()
                        return
                    }
                    val input = InputImage.fromMediaImage(
                        mediaImage,
                        imageProxy.imageInfo.rotationDegrees,
                    )
                    val recognizer = textRecognizer
                    if (recognizer == null) {
                        imageProxy.close()
                        return
                    }
                    recognizer.process(input)
                        .addOnSuccessListener { visionText ->
                            val candidates = extractCandidates(visionText)
                            runOnUiThread {
                                ocrFrozen = true
                                updateModeButtons()
                                lastCandidates = candidates
                                renderOcrCandidates(candidates)
                                if (candidates.isEmpty()) {
                                    statusText.text = "Aucun texte net détecté — rapprochez-vous ou activez 2x"
                                }
                            }
                        }
                        .addOnFailureListener { e ->
                            runOnUiThread {
                                statusText.text = "Erreur OCR : ${e.localizedMessage ?: e.javaClass.simpleName}"
                            }
                        }
                        .addOnCompleteListener {
                            imageProxy.close()
                        }
                }

                override fun onError(exception: ImageCaptureException) {
                    runOnUiThread {
                        statusText.text = "Capture échouée : ${exception.localizedMessage ?: exception.message}"
                    }
                }
            },
        )
    }

    @OptIn(ExperimentalGetImage::class)
    private fun analyzeFrame(imageProxy: ImageProxy) {
        if (completed) {
            imageProxy.close()
            return
        }
        val mediaImage = imageProxy.image
        if (mediaImage == null) {
            imageProxy.close()
            return
        }
        val image = InputImage.fromMediaImage(mediaImage, imageProxy.imageInfo.rotationDegrees)

        if (scanMode == "barcode") {
            val scanner = barcodeScanner
            if (scanner == null) {
                imageProxy.close()
                return
            }
            scanner.process(image)
                .addOnSuccessListener { barcodes ->
                    val raw = barcodes.firstOrNull { !it.rawValue.isNullOrBlank() }?.rawValue
                    if (!raw.isNullOrBlank()) {
                        runOnUiThread { returnResult(raw) }
                    }
                }
                .addOnFailureListener { e ->
                    runOnUiThread {
                        statusText.text = "Erreur scan : ${e.localizedMessage ?: e.javaClass.simpleName}"
                    }
                }
                .addOnCompleteListener {
                    imageProxy.close()
                }
        } else {
            val now = System.currentTimeMillis()
            val recognizer = textRecognizer
            if (ocrFrozen || recognizer == null || now - lastAnalyzedAtMs < 350L) {
                imageProxy.close()
                return
            }
            lastAnalyzedAtMs = now
            recognizer.process(image)
                .addOnSuccessListener { visionText ->
                    val candidates = extractCandidates(visionText)
                    if (candidates != lastCandidates) {
                        lastCandidates = candidates
                        runOnUiThread { renderOcrCandidates(candidates) }
                    }
                }
                .addOnFailureListener { e ->
                    runOnUiThread {
                        statusText.text = "Erreur OCR : ${e.localizedMessage ?: e.javaClass.simpleName}"
                    }
                }
                .addOnCompleteListener {
                    imageProxy.close()
                }
        }
    }

    private fun extractCandidates(visionText: Text): List<Candidate> {
        val rawText = visionText.text
        val joinedHyphens = rawText
            .replace("-\n", "-")
            .replace(" - ", "-")
            .replace("—", "-")
            .replace("–", "-")
            .uppercase(Locale.ROOT)

        val keys = linkedSetOf<String>()
        for (m in HYPHEN_KEY_REGEX.findAll(joinedHyphens)) {
            keys.add(m.value)
        }
        for (m in SPACED_KEY_REGEX.findAll(joinedHyphens)) {
            val normalized = m.groupValues[1].trim().replace(Regex("\\s+"), "-")
            if (normalized.count { it == '-' } >= 2) {
                keys.add(normalized)
            }
        }
        for (m in LABEL_VALUE_REGEX.findAll(joinedHyphens)) {
            val v = m.groupValues[1].trim()
            if (v.length >= 6) keys.add(v)
        }

        val candidates = mutableListOf<Candidate>()
        for (k in keys) {
            candidates.add(Candidate(value = k, label = "Clé détectée : $k", isKeyMatch = true))
        }

        val rawLines = visionText.textBlocks
            .flatMap { it.lines }
            .map { it.text.trim() }
            .filter { it.length >= 4 }
            .distinct()

        for (line in rawLines) {
            if (keys.any { it.equals(line, ignoreCase = true) }) continue
            candidates.add(Candidate(value = line, label = line, isKeyMatch = false))
            if (candidates.size >= 10) break
        }
        return candidates
    }

    private fun renderOcrCandidates(candidates: List<Candidate>) {
        ocrList.removeAllViews()
        if (candidates.isEmpty()) {
            val empty = TextView(this).apply {
                text = "Aucun texte détecté..."
                setTextColor(Color.parseColor("#94A3B8"))
                gravity = Gravity.CENTER
                setPadding(0, dp(16), 0, dp(16))
            }
            ocrList.addView(empty)
            return
        }
        for (item in candidates) {
            val itemBtn = Button(this).apply {
                text = item.label
                setTextColor(Color.WHITE)
                textSize = 13.5f
                isAllCaps = false
                gravity = Gravity.START or Gravity.CENTER_VERTICAL
                setPadding(dp(12), dp(8), dp(12), dp(8))
                background = pillBackground(
                    Color.parseColor(if (item.isKeyMatch) "#FF059669" else "#1E293B"),
                    10,
                )
                setOnClickListener { returnResult(item.value) }
            }
            val lp = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply {
                bottomMargin = dp(6)
            }
            ocrList.addView(itemBtn, lp)
        }
    }
}
