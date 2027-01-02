package io.github.pablovasquezc.hipbot

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var scratch: Scratch? = null

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        scratch?.cerrar()
        scratch = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hipbot/scratch")
            .setMethodCallHandler(Scratch(applicationContext).also { scratch = it })
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hipbot/instagram")
            .setMethodCallHandler { llamada, respuesta ->
                if (llamada.method != "publicar") {
                    respuesta.notImplemented()
                } else {
                    try {
                        respuesta.success(
                            publicar(
                                llamada.argument<ByteArray>("bytes")!!,
                                llamada.argument<String>("nombre")!!,
                            ),
                        )
                    } catch (e: Exception) {
                        respuesta.error("instagram", e.message, null)
                    }
                }
            }
    }

    /** Abre Instagram con la imagen puesta. Es falso si no está instalado. */
    private fun publicar(bytes: ByteArray, nombre: String): Boolean {
        // La carpeta y el proveedor son los que ya declara share_plus.
        val carpeta = File(cacheDir, "share_plus").apply { mkdirs() }
        carpeta.listFiles()?.forEach { it.delete() }
        val archivo = File(carpeta, nombre).apply { writeBytes(bytes) }
        val uri = FileProvider.getUriForFile(
            this,
            "$packageName.flutter.share_provider",
            archivo,
        )
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "image/png"
            setPackage("com.instagram.android")
            putExtra(Intent.EXTRA_STREAM, uri)
            clipData = ClipData.newRawUri(null, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        return try {
            startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }
}
