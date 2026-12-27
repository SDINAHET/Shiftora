package fr.shiftora.shiftora

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.graphics.pdf.PdfDocument
import android.graphics.Paint
import android.graphics.Typeface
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
    private var archiveReply: MethodChannel.Result? = null
    private var archivePassword = ""
    private var archiveState = ""
    private val archiveStage by lazy { File(cacheDir,"shiftora-archive-stage") }
    private var pending: MethodChannel.Result? = null
    private var receiptReply: MethodChannel.Result? = null
    private var receiptDate: String = ""
    private var icsReply: MethodChannel.Result? = null
    private var icsText: String = ""
    private var pdfReply: MethodChannel.Result? = null
    private var pdfLines: List<String> = emptyList()
    private val worker = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"shiftora/archive").setMethodCallHandler { call,result ->
            when(call.method){
                "export","import" -> {
                    if(android.os.Build.VERSION.SDK_INT<26){result.error("version","Android 8 requis",null);return@setMethodCallHandler}
                    if(archiveReply!=null){result.error("busy","Sauvegarde en cours",null);return@setMethodCallHandler}
                    val password=call.argument<String>("password")?:""
                    if(password.length !in 12..256){result.error("password","Mot de passe invalide",null);return@setMethodCallHandler}
                    archiveReply=result;archivePassword=password;archiveState=call.argument<String>("state")?:""
                    val export=call.method=="export"
                    try{startActivityForResult(Intent(if(export)Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT).apply{
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type=if(export)"application/octet-stream" else "*/*"
                        if(export)putExtra(Intent.EXTRA_TITLE,"Shiftora.shiftora")
                    },if(export)908 else 909)}catch(_:Exception){archiveReply=null;archivePassword="";archiveState="";result.error("picker","Fichier inaccessible",null)}
                }
                "commit" -> worker.execute{
                    try{val count=SecureArchive.commit(archiveStage,File(filesDir,"receipts"));runOnUiThread{result.success(count)}}
                    catch(_:Exception){runOnUiThread{result.error("restore","Photos non restaurées intégralement",null)}}
                }
                "discard" -> worker.execute{archiveStage.deleteRecursively();runOnUiThread{result.success(true)}}
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shiftora/schedule").setMethodCallHandler { call,result ->
            when(call.method) {
                "sync" -> {
                    val times=call.argument<List<Number>>("times")?.map { it.toLong() } ?: emptyList()
                    ShiftoraSchedule.sync(this,times,call.argument<Boolean>("enabled") ?: false,call.argument<Int>("minutes") ?: 30)
                    result.success(true)
                }
                "permission" -> {
                    if(android.os.Build.VERSION.SDK_INT>=33 && checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS)!=android.content.pm.PackageManager.PERMISSION_GRANTED) requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),905)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shiftora/export").setMethodCallHandler { call, result ->
            if (call.method == "ics") {
                if (icsReply != null) { result.error("busy","Export en cours",null); return@setMethodCallHandler }
                icsText = call.argument<String>("text") ?: ""
                if (icsText.length > 20000000) { result.error("size","Calendrier trop grand",null); return@setMethodCallHandler }
                icsReply = result
                try {
                    startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "text/calendar"
                        putExtra(Intent.EXTRA_TITLE,"Shiftora.ics")
                    },906)
                } catch (_: Exception) { icsReply = null; icsText = ""; result.error("picker","Export indisponible",null) }
                return@setMethodCallHandler
            }
            if (call.method != "pdf") { result.notImplemented(); return@setMethodCallHandler }
            if (pdfReply != null) { result.error("busy","Export en cours",null); return@setMethodCallHandler }
            pdfLines = call.argument<List<String>>("lines")?.take(10000) ?: emptyList()
            pdfReply = result
            try {
                startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "application/pdf"
                    putExtra(Intent.EXTRA_TITLE,call.argument<String>("name") ?: "Shiftora.pdf")
                },904)
            } catch (e: Exception) { pdfReply = null; result.error("picker","Export indisponible",null) }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shiftora/receipts").setMethodCallHandler { call,result ->
            val day=call.argument<String>("day") ?: ""
            if (!day.matches(Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}"))) { result.error("date","Date invalide",null); return@setMethodCallHandler }
            val folder=File(filesDir,"receipts/$day")
            when(call.method) {
                "list" -> result.success(folder.listFiles()?.filter { it.isFile }?.sortedBy { it.name }?.map { it.absolutePath } ?: emptyList<String>())
                "delete" -> {
                    val file=File(call.argument<String>("path") ?: "")
                    result.success(file.parentFile == folder && file.isFile && file.delete())
                }
                "import" -> {
                    if(receiptReply!=null) { result.error("busy","Import en cours",null); return@setMethodCallHandler }
                    receiptReply=result
                    receiptDate=day
                    try { startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type="image/*"
                    },907) } catch (_:Exception) { receiptReply=null;result.error("picker","Import indisponible",null) }
                }
                else -> result.notImplemented()
            }
        }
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
        if(requestCode==908||requestCode==909){
            val reply=archiveReply?:return
            val password=archivePassword;val state=archiveState;val uri=data?.data
            archivePassword="";archiveState=""
            if(resultCode!=Activity.RESULT_OK||uri==null){archiveReply=null;reply.success(null);return}
            worker.execute{
                try{
                    val value:Any=if(requestCode==908){
                        val encrypted=SecureArchive.export(state,File(filesDir,"receipts"),password)
                        contentResolver.openOutputStream(uri,"w")!!.use{it.write(encrypted)}
                        true
                    }else{
                        contentResolver.openInputStream(uri)!!.use{SecureArchive.stage(it,password,archiveStage)}
                    }
                    runOnUiThread{archiveReply=null;reply.success(value)}
                }catch(_:Exception){runOnUiThread{archiveReply=null;reply.error("archive","Archive invalide, trop volumineuse ou mot de passe incorrect",null)}}
            }
            return
        }
        if (requestCode == 907) {
            val reply=receiptReply ?: return
            val uri=data?.data
            val folder=File(filesDir,"receipts/$receiptDate")
            if(resultCode!=Activity.RESULT_OK || uri==null) { receiptReply=null;reply.success(null);return }
            worker.execute {
                var file: File? = null
                try {
                    folder.mkdirs()
                    val target=File(folder,"${System.currentTimeMillis()}.jpg")
                    file=target
                    contentResolver.openInputStream(uri)!!.use { input ->
                        target.outputStream().use { output ->
                            val buffer=ByteArray(8192)
                            var total=0L
                            while(true) {
                                val n=input.read(buffer)
                                if(n<0)break
                                total+=n
                                require(total<=20L*1024*1024)
                                output.write(buffer,0,n)
                            }
                        }
                    }
                    val opts=BitmapFactory.Options().apply { inJustDecodeBounds=true }
                    BitmapFactory.decodeFile(target.absolutePath,opts)
                    require(opts.outWidth>0 && opts.outHeight>0 && opts.outWidth.toLong()*opts.outHeight<=100000000)
                    runOnUiThread { receiptReply=null;reply.success(target.absolutePath) }
                } catch (_:Exception) { file?.delete();runOnUiThread { receiptReply=null;reply.error("read","Image invalide ou trop grande",null) } }
            }
            return
        }
        if (requestCode == 906) {
            val reply = icsReply ?: return
            val content = icsText
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) { icsReply = null; icsText = ""; reply.success(false); return }
            worker.execute {
                try {
                    contentResolver.openOutputStream(uri,"w")!!.use { it.write(content.toByteArray(Charsets.UTF_8)) }
                    runOnUiThread { icsReply = null; icsText = ""; reply.success(true) }
                } catch (_: Exception) { runOnUiThread { icsReply = null; icsText = ""; reply.error("write","Export impossible",null) } }
            }
            return
        }
        if (requestCode == 904) {
            val reply = pdfReply ?: return
            val lines = pdfLines
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) { pdfReply = null; pdfLines = emptyList(); reply.success(false); return }
            worker.execute {
                try {
                    val doc = PdfDocument()
                    try {
                        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { textSize = 11f; color = Color.BLACK; typeface = Typeface.create("sans-serif", Typeface.NORMAL) }
                        val wrapped = mutableListOf<String>()
                        for (line in lines) {
                            if (line.isEmpty()) { wrapped.add(""); continue }
                            var remaining = line
                            while (remaining.isNotEmpty()) {
                                val n = paint.breakText(remaining,true,500f,null).coerceAtLeast(1)
                                wrapped.add(remaining.substring(0,n))
                                remaining = remaining.substring(n)
                            }
                        }
                        for ((index, chunk) in wrapped.ifEmpty { listOf("") }.chunked(47).withIndex()) {
                            val page = doc.startPage(PdfDocument.PageInfo.Builder(595,842,index+1).create())
                            page.canvas.drawText("Shiftora",42f,42f,paint)
                            chunk.forEachIndexed { i,line -> page.canvas.drawText(line,42f,66f+i*15f,paint) }
                            page.canvas.drawText("${index+1}",530f,810f,paint)
                            doc.finishPage(page)
                        }
                        contentResolver.openOutputStream(uri,"w")!!.use { doc.writeTo(it) }
                    } finally { doc.close() }
                    runOnUiThread { pdfReply = null; pdfLines = emptyList(); reply.success(true) }
                } catch (_: Exception) { runOnUiThread { pdfReply = null; pdfLines = emptyList(); reply.error("write","Export impossible",null) } }
            }
            return
        }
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
