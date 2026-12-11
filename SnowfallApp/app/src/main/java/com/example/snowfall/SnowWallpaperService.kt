package com.example.snowfall

import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.os.Handler
import android.os.Looper
import android.service.wallpaper.WallpaperService
import android.view.SurfaceHolder
import kotlin.math.sin

class SnowWallpaperService : WallpaperService() {

    override fun onCreateEngine(): Engine = SnowEngine()

    private inner class SnowEngine : Engine() {

        private class Flake(
            var x: Float, var y: Float, var r: Float,
            var speed: Float, var phase: Float, var drift: Float
        )

        private val handler = Handler(Looper.getMainLooper())
        private var width = 0
        private var height = 0
        private var running = false

        private val rnd = java.util.Random()
        private var flakes = mutableListOf<Flake>()

        private val bgPaint = Paint()
        private val hazePaint = Paint()
        private val flakePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }

        private var wind = 0f
        private var windTarget = 0f
        private var frame = 0L

        private fun randomFlake(w: Float, h: Float): Flake {
            val r = 1.5f + rnd.nextFloat() * 4.5f
            return Flake(
                x = rnd.nextFloat() * w,
                y = -r * 2f - rnd.nextFloat() * h * 0.2f,
                r = r,
                speed = 1.2f + r * 0.35f,
                phase = rnd.nextFloat() * (2.0 * Math.PI).toFloat(),
                drift = 0.4f + rnd.nextFloat() * 1.2f
            )
        }

        private fun initSnow(w: Int, h: Int) {
            val target = (80 + (w * h) / 9000).coerceAtMost(350)
            val list = ArrayList<Flake>(target)
            repeat(target) {
                val f = randomFlake(w.toFloat(), h.toFloat())
                f.y = rnd.nextFloat() * h
                list.add(f)
            }
            flakes = list
        }

        private fun setupShaders() {
            bgPaint.shader = LinearGradient(
                0f, 0f, 0f, height.toFloat(),
                Color.rgb(24, 32, 58), Color.rgb(64, 82, 130),
                Shader.TileMode.CLAMP
            )
            hazePaint.shader = LinearGradient(
                0f, height * 0.75f, 0f, height.toFloat(),
                Color.TRANSPARENT, Color.argb(70, 210, 225, 255),
                Shader.TileMode.CLAMP
            )
        }

        override fun onVisibilityChanged(visible: Boolean) {
            running = visible
            handler.removeCallbacks(drawRunner)
            if (visible) handler.post(drawRunner)
        }

        override fun onSurfaceChanged(holder: SurfaceHolder?, format: Int, w: Int, h: Int) {
            super.onSurfaceChanged(holder, format, w, h)
            width = w
            height = h
            setupShaders()
            initSnow(w, h)
        }

        override fun onDestroy() {
            super.onDestroy()
            running = false
            handler.removeCallbacks(drawRunner)
        }

        private fun drawFrame() {
            val canvas = surfaceHolder.lockCanvas() ?: return
            try {
                if (width == 0 || height == 0) return
                frame++
                if (frame % 240L == 0L) windTarget = (rnd.nextFloat() - 0.5f) * 2.2f
                wind += (windTarget - wind) * 0.005f

                canvas.drawPaint(bgPaint)

                val wf = width.toFloat()
                for (f in flakes) {
                    f.y += f.speed
                    f.phase += 0.03f
                    f.x += wind * f.drift * 1.6f + sin(f.phase) * f.drift

                    if (f.x < -20f) f.x += wf + 40f
                    if (f.x > wf + 20f) f.x -= wf + 40f

                    if (f.y > height + f.r * 2f) {
                        val nf = randomFlake(wf, height.toFloat())
                        nf.x = f.x
                        f.x = nf.x; f.y = nf.y; f.r = nf.r
                        f.speed = nf.speed; f.phase = nf.phase; f.drift = nf.drift
                    }

                    flakePaint.alpha = (120 + ((f.r - 1.5f) / 4.5f * 100f).toInt()).coerceIn(120, 255)
                    canvas.drawCircle(f.x, f.y, f.r, flakePaint)
                }

                canvas.drawRect(0f, height * 0.75f, wf, height.toFloat(), hazePaint)
            } finally {
                surfaceHolder.unlockCanvasAndPost(canvas)
            }
        }

        private val drawRunner = object : Runnable {
            override fun run() {
                if (!running) return
                drawFrame()
                handler.postDelayed(this, 16)
            }
        }
    }
}
