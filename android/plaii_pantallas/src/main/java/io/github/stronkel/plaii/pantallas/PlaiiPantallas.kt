package io.github.stronkel.plaii.pantallas

import android.app.Presentation
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.hardware.display.DisplayManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Display
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import java.nio.ByteBuffer

/**
 * Segunda pantalla para Plaii (AYN Thor, AYANEO Pocket DS, accesorio de Retroid…).
 * Godot pinta solo en la pantalla principal: aquí se abre una Presentation en la otra y se
 * dibuja la imagen que Plaii manda (RGBA8) en cada frame. Los toques vuelven con la señal «toque».
 */
class PlaiiPantallas(godot: Godot) : GodotPlugin(godot) {

    private val principal = Handler(Looper.getMainLooper())
    private var vista: Vista? = null
    private var presentacion: Presentation? = null
    private val cerrojo = Any()
    private var bitmap: Bitmap? = null

    override fun getPluginName() = "PlaiiPantallas"

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo("toque", Integer::class.java, Integer::class.java, Integer::class.java),
        SignalInfo("pantallas_cambiadas"),
    )

    private val gestor: DisplayManager?
        get() = activity?.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager?

    private val oyente = object : DisplayManager.DisplayListener {
        override fun onDisplayAdded(id: Int) = emitSignal("pantallas_cambiadas")
        override fun onDisplayRemoved(id: Int) = emitSignal("pantallas_cambiadas")
        override fun onDisplayChanged(id: Int) {}
    }

    override fun onMainCreate(activity: android.app.Activity?): View? {
        gestor?.registerDisplayListener(oyente, principal)
        return null
    }

    override fun onMainDestroy() {
        gestor?.unregisterDisplayListener(oyente)
        ocultar()
    }

    /** La otra pantalla: primero las de presentación; si no, cualquiera que no sea la principal. */
    private fun otra(): Display? {
        val g = gestor ?: return null
        val actual = activity?.windowManager?.defaultDisplay?.displayId ?: Display.DEFAULT_DISPLAY
        return g.getDisplays(DisplayManager.DISPLAY_CATEGORY_PRESENTATION).firstOrNull { it.displayId != actual }
            ?: g.displays.firstOrNull { it.displayId != actual }
    }

    @UsedByGodot
    fun pantallas(): Int = gestor?.displays?.size ?: 1

    @UsedByGodot
    fun ancho(): Int {
        val d = otra() ?: return 0
        val m = android.util.DisplayMetrics()
        @Suppress("DEPRECATION") d.getRealMetrics(m)
        return m.widthPixels
    }

    @UsedByGodot
    fun alto(): Int {
        val d = otra() ?: return 0
        val m = android.util.DisplayMetrics()
        @Suppress("DEPRECATION") d.getRealMetrics(m)
        return m.heightPixels
    }

    @UsedByGodot
    fun mostrar() {
        principal.post {
            val act = activity ?: return@post
            val d = otra() ?: return@post
            if (presentacion != null) return@post
            val p = object : Presentation(act, d) {
                override fun onCreate(savedInstanceState: Bundle?) {
                    super.onCreate(savedInstanceState)
                    window?.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    val v = Vista(context)
                    vista = v
                    setContentView(v)
                }
            }
            presentacion = p
            try {
                p.show()
            } catch (e: Exception) {
                presentacion = null
            }
        }
    }

    @UsedByGodot
    fun ocultar() {
        principal.post {
            presentacion?.dismiss()
            presentacion = null
            vista = null
        }
    }

    /** Llega desde Godot (hilo de render): se copia al bitmap y se pide dibujar. */
    @UsedByGodot
    fun poner_imagen(datos: ByteArray, w: Int, h: Int) {
        if (w <= 0 || h <= 0 || datos.size < w * h * 4) return
        synchronized(cerrojo) {
            var b = bitmap
            if (b == null || b.width != w || b.height != h) {
                b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                bitmap = b
            }
            b!!.copyPixelsFromBuffer(ByteBuffer.wrap(datos, 0, w * h * 4))
        }
        vista?.postInvalidate()
    }

    private inner class Vista(ctx: Context) : View(ctx) {
        private val pintura = Paint(Paint.FILTER_BITMAP_FLAG)
        private val destino = Rect()

        override fun onDraw(canvas: Canvas) {
            synchronized(cerrojo) {
                val b = bitmap ?: return
                destino.set(0, 0, width, height)
                canvas.drawBitmap(b, null, destino, pintura)
            }
        }

        override fun onTouchEvent(e: MotionEvent): Boolean {
            val accion = when (e.actionMasked) {
                MotionEvent.ACTION_DOWN, MotionEvent.ACTION_POINTER_DOWN -> 0
                MotionEvent.ACTION_MOVE -> 1
                MotionEvent.ACTION_UP, MotionEvent.ACTION_POINTER_UP, MotionEvent.ACTION_CANCEL -> 2
                else -> return true
            }
            emitSignal("toque", e.x.toInt(), e.y.toInt(), accion)
            return true
        }
    }
}
