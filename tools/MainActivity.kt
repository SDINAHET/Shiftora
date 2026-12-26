package fr.shiftora.shiftora

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private val worker = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shiftora/contract").setMethodCallHandler { call, result ->
            if (call.method != "readContract") { result.notImplemented(); return@setMethodCallHandler }
            if (pending != null) { result.error("busy", "Lecture en cours", null); return@setMethodCallHandler }
            pending = result
            try {
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/pdf", "image/jpeg", "image/png", "image/webp"))
                }
                startActivityForResult(intent, 903)
            } catch (e: Exception) { pending = null; result.error("picker", "Sélecteur indisponible", null) }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 903) return
        val reply = pending ?: return
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) { pending = null; reply.success(null); return }
        worker.execute {
            var temp: File? = null
            try {
                val mime = contentResolver.getType(uri)
                val file = File.createTempFile("contract-", ".tmp", cacheDir)
                temp = file
                contentResolver.openInputStream(uri)!!.use { input ->
                    file.outputStream().use { output ->
                        val buffer = ByteArray(8192)
                        var size = 0L
                        while (true) {
                            val n = input.read(buffer)
                            if (n < 0) break
                            size += n
                            require(size <= 20L * 1024 * 1024) { "Document trop volumineux" }
                            output.write(buffer,0,n)
                        }
                    }
                }
                val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
                val text = try {
                    if (mime == "application/pdf") {
                        val parts = mutableListOf<String>()
                        PdfRenderer(ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)).use { pdf ->
                            require(pdf.pageCount <= 6) { "Maximum six pages" }
                            for (i in 0 until pdf.pageCount) {
                                pdf.openPage(i).use { page ->
                                    val scale = 2000.0 / maxOf(page.width, page.height)
                                    val bitmap = Bitmap.createBitmap(maxOf(1,(page.width*scale).toInt()), maxOf(1,(page.height*scale).toInt()), Bitmap.Config.ARGB_8888)
                                    try {
                                        bitmap.eraseColor(Color.WHITE)
                                        page.render(bitmap,null,null,PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                                        parts.add(Tasks.await(recognizer.process(InputImage.fromBitmap(bitmap,0))).text)
                                    } finally { bitmap.recycle() }
                                }
                            }
                        }
                        parts.joinToString("\n")
                    } else {
                        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                        BitmapFactory.decodeFile(file.path, options)
                        require(options.outWidth > 0 && options.outHeight > 0) { "Image invalide" }
                        var sample = 1
                        while (maxOf(options.outWidth, options.outHeight)/sample > 3000) sample *= 2
                        val bitmap = BitmapFactory.decodeFile(file.path, BitmapFactory.Options().apply { inSampleSize = sample }) ?: error("Image invalide")
                        try {
                            val rotation = try {
                                when(android.media.ExifInterface(file.path).getAttributeInt(android.media.ExifInterface.TAG_ORIENTATION,1)) { 3 -> 180; 6 -> 90; 8 -> 270; else -> 0 }
                            } catch (_: Exception) { 0 }
                            Tasks.await(recognizer.process(InputImage.fromBitmap(bitmap,rotation))).text
                        } finally { bitmap.recycle() }
                    }
                } finally { recognizer.close() }
                runOnUiThread { pending = null; reply.success(text.take(50000)) }
            } catch (e: Exception) {
                runOnUiThread { pending = null; reply.error("read", "Document illisible, limite 20 Mo et 6 pages", null) }
            } finally { temp?.delete() }
        }
    }
}
