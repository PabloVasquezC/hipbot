package io.github.pablovasquezc.hipbot

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteOrder
import java.util.concurrent.Executors
import kotlin.concurrent.thread

/** El vinilo bajo el dedo. Lo usa lib/voz/scratch_nativo.dart. */
class Scratch(private val contexto: Context) : MethodChannel.MethodCallHandler {
    private companion object {
        /** Una pista más larga se guarda en mono, para no llenar la memoria. */
        const val LARGA = 150
        const val MAS_LARGA = 600
    }

    private val aguja = Aguja()
    private val principal = Handler(Looper.getMainLooper())
    private val taller = Executors.newSingleThreadExecutor()
    private var sonido: Sonido? = null

    @Volatile
    private var pedida: String? = null

    init {
        thread(name = "scratch", isDaemon = true) { tocar() }
    }

    override fun onMethodCall(llamada: MethodCall, respuesta: MethodChannel.Result) {
        when (llamada.method) {
            "cargar" -> return cargar(llamada.arguments as String, respuesta)
            "agarrar" -> sonido?.let {
                aguja.agarrar(
                    it,
                    llamada.argument<Double>("van")!!,
                    llamada.argument<Double>("velocidad")!!,
                    llamada.argument<Double>("nivel")!!,
                )
            }
            "girar" -> aguja.girar(llamada.arguments as Double)
            "soltar" -> aguja.soltar()
            else -> return respuesta.notImplemented()
        }
        respuesta.success(null)
    }

    fun cerrar() {
        pedida = null
        aguja.cerrar()
        taller.shutdown()
    }

    /** Contesta si la pista de [ruta] quedó lista para scratchear. */
    private fun cargar(ruta: String, respuesta: MethodChannel.Result) {
        pedida = ruta
        // La anterior se suelta antes, para no tener dos en memoria.
        sonido = null
        taller.execute {
            val leido = try {
                decodificar(ruta) { pedida != ruta }
            } catch (e: Throwable) {
                // También si no cabe en la memoria: la pista sigue sonando igual.
                Log.w("hipbot", "Aquí no se puede scratchear", e)
                null
            }
            principal.post {
                if (pedida == ruta) sonido = leido
                respuesta.success(leido != null && pedida == ruta)
            }
        }
    }

    private fun decodificar(ruta: String, cancelado: () -> Boolean): Sonido? {
        val lector = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            lector.setDataSource(ruta)
            val cual = (0 until lector.trackCount).firstOrNull {
                lector.getTrackFormat(it).getString(MediaFormat.KEY_MIME)
                    ?.startsWith("audio/") == true
            } ?: return null
            lector.selectTrack(cual)
            val formato = lector.getTrackFormat(cual)
            val dura = if (formato.containsKey(MediaFormat.KEY_DURATION)) {
                formato.getLong(MediaFormat.KEY_DURATION) / 1e6
            } else {
                60.0
            }
            val deco = MediaCodec.createDecoderByType(
                formato.getString(MediaFormat.KEY_MIME)!!,
            )
            codec = deco
            deco.configure(formato, null, null, 0)
            deco.start()

            var datos = ShortArray(0)
            var van = 0
            var hz = 0
            var entran = 0
            var salen = 0
            var conComa = false
            val info = MediaCodec.BufferInfo()
            var leido = false
            while (!cancelado()) {
                if (!leido) {
                    val i = deco.dequeueInputBuffer(10_000)
                    if (i >= 0) {
                        val n = lector.readSampleData(deco.getInputBuffer(i)!!, 0)
                        leido = n < 0
                        if (leido) {
                            deco.queueInputBuffer(
                                i, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                            )
                        } else {
                            deco.queueInputBuffer(i, 0, n, lector.sampleTime, 0)
                            lector.advance()
                        }
                    }
                }
                val i = deco.dequeueOutputBuffer(info, 10_000)
                if (i < 0) continue
                if (info.size > 0) {
                    if (hz == 0) {
                        val sale = deco.outputFormat
                        hz = sale.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                        entran = sale.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                        salen = if (dura > LARGA) 1 else minOf(2, entran)
                        conComa = sale.containsKey(MediaFormat.KEY_PCM_ENCODING) &&
                            sale.getInteger(MediaFormat.KEY_PCM_ENCODING) ==
                            AudioFormat.ENCODING_PCM_FLOAT
                        val caben = minOf(dura + 1, MAS_LARGA.toDouble())
                        datos = ShortArray((caben * hz).toInt() * salen)
                    }
                    val trozo = deco.getOutputBuffer(i)!!
                    trozo.position(info.offset)
                    trozo.limit(info.offset + info.size)
                    trozo.order(ByteOrder.nativeOrder())
                    val cortos = if (conComa) null else trozo.asShortBuffer()
                    val comas = if (conComa) trozo.asFloatBuffer() else null
                    fun muestra(j: Int): Int = cortos?.get(j)?.toInt()
                        ?: (comas!!.get(j) * 32767).toInt().coerceIn(-32768, 32767)
                    val cuadros = (cortos?.remaining() ?: comas!!.remaining()) / entran
                    if (van + cuadros * salen > datos.size &&
                        datos.size < MAS_LARGA * hz * salen
                    ) {
                        datos = datos.copyOf(
                            maxOf(datos.size * 3 / 2, van + cuadros * salen),
                        )
                    }
                    for (q in 0 until minOf(cuadros, (datos.size - van) / salen)) {
                        if (salen == 1 && entran > 1) {
                            val suma = muestra(q * entran) + muestra(q * entran + 1)
                            datos[van++] = (suma / 2).toShort()
                        } else {
                            for (c in 0 until salen) {
                                datos[van++] = muestra(q * entran + c).toShort()
                            }
                        }
                    }
                }
                deco.releaseOutputBuffer(i, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                    if (van == 0) return null
                    // El largo justo: ahí la pista da la vuelta.
                    return Sonido(if (van == datos.size) datos else datos.copyOf(van), salen, hz)
                }
            }
            return null
        } finally {
            codec?.release()
            lector.release()
        }
    }

    /** El hilo del sonido: duerme hasta que agarran el vinilo. */
    private fun tocar() {
        Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO)
        var parlante: AudioTrack? = null
        try {
            val audio = contexto.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            fun dato(cual: String, comun: Int) =
                audio.getProperty(cual)?.toIntOrNull()?.takeIf { it > 0 } ?: comun
            // A la velocidad propia del teléfono, que es como menos demora.
            val hz = dato(AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE, 48000)
            val cuadros = dato(AudioManager.PROPERTY_OUTPUT_FRAMES_PER_BUFFER, 256)
            val bloque = ShortArray(2 * cuadros)
            while (aguja.esperar()) {
                val suena = parlante ?: armar(hz, cuadros).also { parlante = it }
                suena.play()
                var bien = true
                while (bien && aguja.llenar(bloque, hz)) {
                    bien = suena.write(bloque, 0, bloque.size) >= 0
                }
                if (bien) {
                    suena.stop()
                } else {
                    // Pasa al cambiar de parlante a audífonos: se arma de nuevo.
                    suena.release()
                    parlante = null
                }
            }
        } catch (e: Exception) {
            Log.w("hipbot", "El scratch no pudo sonar", e)
        } finally {
            parlante?.release()
        }
    }

    private fun armar(hz: Int, cuadros: Int): AudioTrack {
        val minimo = AudioTrack.getMinBufferSize(
            hz, AudioFormat.CHANNEL_OUT_STEREO, AudioFormat.ENCODING_PCM_16BIT,
        )
        val parlante = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_GAME)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build(),
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setSampleRate(hz)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .build(),
            )
            .setBufferSizeInBytes(maxOf(minimo, 3 * cuadros * 4))
            .apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    setPerformanceMode(AudioTrack.PERFORMANCE_MODE_LOW_LATENCY)
                }
            }
            .build()
        // Mientras menos espera en la fila, más pegado a la mano suena.
        parlante.setBufferSizeInFrames(3 * cuadros)
        return parlante
    }
}
