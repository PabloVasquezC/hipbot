package io.github.pablovasquezc.hipbot

import kotlin.math.abs
import kotlin.math.floor
import kotlin.math.min

/** Una pista ya decodificada, con los canales intercalados. */
class Sonido(val datos: ShortArray, val canales: Int, val hz: Int) {
    val largo = datos.size / canales
}

/**
 * Lee la pista hacia adelante y hacia atrás, a la velocidad de la mano. Es la misma
 * cuenta que web/scratch.js. Los tiempos van en segundos de grabación.
 */
class Aguja {
    private companion object {
        /** Qué tan rápido la aguja alcanza a la mano, en 1/s. Más cerca zumba. */
        const val AGARRE = 60.0
        const val TOPE = 8.0
    }

    @Suppress("PLATFORM_CLASS_MAPPED_TO_KOTLIN")
    private val candado = Object()
    private var sonido: Sonido? = null
    private var tomado = false
    private var cerrada = false
    private var van = 0.0
    private var va = 0.0
    private var base = 0.0
    private var mano = 0.0
    private var volumen = 0.0
    private var nivel = 0.0

    fun agarrar(sonido: Sonido, desde: Double, velocidad: Double, nivel: Double) {
        if (sonido.largo == 0) return
        synchronized(candado) {
            this.sonido = sonido
            this.nivel = nivel
            van = desde
            va = velocidad
            // Lo que alcanza a girar mientras la mano lo frena.
            base = van + va / AGARRE
            mano = base
            tomado = true
            candado.notifyAll()
        }
    }

    /** Dónde va la mano: a cuántos segundos de grabación de donde agarró. */
    fun girar(segundos: Double) = synchronized(candado) {
        if (tomado) mano = base + segundos
    }

    fun soltar() = synchronized(candado) { tomado = false }

    fun cerrar() = synchronized(candado) {
        cerrada = true
        sonido = null
        candado.notifyAll()
    }

    /** Espera a que alguien agarre el vinilo. Falso si ya no se usará más. */
    fun esperar(): Boolean = synchronized(candado) {
        while (sonido == null && !cerrada) candado.wait()
        !cerrada
    }

    /** Llena [salida], en estéreo a [hz]. Falso si ya no queda nada que sonar. */
    fun llenar(salida: ShortArray, hz: Int): Boolean = synchronized(candado) {
        val s = sonido ?: return@synchronized false
        val dt = 1.0 / hz
        for (i in 0 until salida.size / 2) {
            val fuerza = AGARRE * AGARRE * (mano - van) - 2 * AGARRE * va
            va = (va + fuerza * dt).coerceIn(-TOPE, TOPE)
            van += va * dt
            // Un vinilo quieto no suena.
            val quiere = if (tomado) min(1.0, 4 * abs(va)) else 0.0
            volumen += (quiere - volumen) * min(1.0, 250 * dt)
            val lugar = (van * s.hz).mod(s.largo.toDouble())
            val a = floor(lugar).toInt() % s.largo
            val b = (a + 1) % s.largo
            val f = lugar - floor(lugar)
            for (c in 0..1) {
                val canal = c % s.canales
                val x = s.datos[a * s.canales + canal].toDouble()
                val y = s.datos[b * s.canales + canal].toDouble()
                salida[2 * i + c] = ((x + (y - x) * f) * volumen * nivel)
                    .coerceIn(-32768.0, 32767.0).toInt().toShort()
            }
        }
        if (!tomado && volumen < 1e-4) sonido = null
        true
    }
}
