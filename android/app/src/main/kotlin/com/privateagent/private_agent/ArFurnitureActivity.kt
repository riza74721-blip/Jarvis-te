package com.privateagent.private_agent

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.opengl.GLES11Ext
import android.opengl.GLES20
import android.opengl.GLSurfaceView
import android.opengl.Matrix
import android.os.Bundle
import android.view.GestureDetector
import android.view.Gravity
import android.view.MotionEvent
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import com.google.ar.core.Anchor
import com.google.ar.core.ArCoreApk
import com.google.ar.core.Config
import com.google.ar.core.Coordinates2d
import com.google.ar.core.Frame
import com.google.ar.core.Plane
import com.google.ar.core.Session
import com.google.ar.core.TrackingState
import com.google.ar.core.exceptions.UnavailableApkTooOldException
import com.google.ar.core.exceptions.UnavailableArcoreNotInstalledException
import com.google.ar.core.exceptions.UnavailableDeviceNotCompatibleException
import com.google.ar.core.exceptions.UnavailableSdkTooOldException
import com.google.ar.core.exceptions.UnavailableUserDeclinedInstallationException
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import java.util.concurrent.ArrayBlockingQueue
import javax.microedition.khronos.egl.EGLConfig
import javax.microedition.khronos.opengles.GL10
import kotlin.math.atan2

/**
 * JARVIS AR (madde 111): mobilya modelini ARCore ile odaya GERÇEK ÖLÇEKTE koyar.
 *
 * Model, Dart'taki mobilya motorunun parça kutularından gelir (mm → m). Ölçek
 * değiştirme bilerek yok: sanal dolap gerçek ölçüsünde durur. Zemin (yatay düzlem)
 * bulunmadan yerleştirme yapılmaz. Bu ekran ARCore'un ölçümüne dayanır; kesin
 * imalat ölçüsü değildir, kesim için metreyle doğrulanmalıdır.
 *
 * Intent: boxes (FloatArray, her kutu: x,y,z,sx,sy,sz mm, köşe = sol-alt-arka),
 * boards (IntArray: 0 gövde, 1 kapak, 2 arkalık), width/depth (mm), label (String).
 */
class ArFurnitureActivity : Activity(), GLSurfaceView.Renderer {
    companion object {
        const val RESULT_KEY = "ar_result"

        // Seçilebilir kapak renkleri (ad, RGB 0..1).
        private val FRONT_COLORS = listOf(
            Triple("Beyaz", floatArrayOf(0.93f, 0.93f, 0.91f), 0),
            Triple("Antrasit", floatArrayOf(0.25f, 0.26f, 0.28f), 0),
            Triple("Ceviz", floatArrayOf(0.45f, 0.30f, 0.18f), 0),
            Triple("Meşe", floatArrayOf(0.72f, 0.56f, 0.36f), 0),
            Triple("Yeşil", floatArrayOf(0.33f, 0.42f, 0.34f), 0),
        )

        fun availability(ctx: Context): String = try {
            ArCoreApk.getInstance().checkAvailability(ctx).name
        } catch (e: Throwable) {
            "UNKNOWN_ERROR"
        }
    }

    private lateinit var surface: GLSurfaceView
    private lateinit var status: TextView
    private var session: Session? = null
    private var installRequested = false
    private val taps = ArrayBlockingQueue<MotionEvent>(8)

    private var boxes = FloatArray(0)
    private var boards = IntArray(0)
    private var widthMm = 0f
    private var depthMm = 0f
    private var label = ""

    @Volatile private var anchor: Anchor? = null
    @Volatile private var yawDeg = 0f
    @Volatile private var visible = true
    @Volatile private var colorIndex = 0
    @Volatile private var lastStatus = ""

    // GL
    private var bgTexture = 0
    private var bgProgram = 0
    private var boxProgram = 0
    private lateinit var quadPos: FloatBuffer
    private lateinit var quadUv: FloatBuffer
    private lateinit var cube: FloatBuffer
    private var viewportW = 1
    private var viewportH = 1
    private var geometryDirty = true

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        boxes = intent.getFloatArrayExtra("boxes") ?: FloatArray(0)
        boards = intent.getIntArrayExtra("boards") ?: IntArray(boxes.size / 6)
        widthMm = intent.getFloatExtra("width", 0f)
        depthMm = intent.getFloatExtra("depth", 0f)
        label = intent.getStringExtra("label") ?: ""

        val root = FrameLayout(this)
        surface = GLSurfaceView(this).apply {
            preserveEGLContextOnPause = true
            setEGLContextClientVersion(2)
            setEGLConfigChooser(8, 8, 8, 8, 16, 0)
            setRenderer(this@ArFurnitureActivity)
            renderMode = GLSurfaceView.RENDERMODE_CONTINUOUSLY
        }
        val gestures = GestureDetector(this, object : GestureDetector.SimpleOnGestureListener() {
            override fun onSingleTapUp(e: MotionEvent): Boolean {
                taps.offer(MotionEvent.obtain(e))
                return true
            }

            override fun onDown(e: MotionEvent): Boolean = true
        })
        surface.setOnTouchListener { _, ev -> gestures.onTouchEvent(ev) }
        root.addView(surface)

        status = TextView(this).apply {
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.argb(150, 0, 0, 0))
            setPadding(24, 16, 24, 16)
            textSize = 15f
        }
        root.addView(status, FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.TOP))

        val bar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setBackgroundColor(Color.argb(150, 0, 0, 0))
            gravity = Gravity.CENTER
        }
        fun btn(text: String, onClick: () -> Unit) = Button(this).apply {
            this.text = text
            isAllCaps = false
            setOnClickListener { onClick() }
            bar.addView(this, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))
        }
        btn("Döndür") { yawDeg = (yawDeg + 15f) % 360f }
        btn("Renk") {
            colorIndex = (colorIndex + 1) % FRONT_COLORS.size
            showStatus("Kapak rengi: ${FRONT_COLORS[colorIndex].first}")
        }
        btn("Önce/Sonra") {
            visible = !visible
            showStatus(if (visible) "Sonra: dolap görünüyor" else "Önce: oda dolapsız")
        }
        btn("Kapat") { finishWith("closed") }
        root.addView(bar, FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.BOTTOM))

        setContentView(root)
        showStatus("Zemini bulmam için telefonu yavaşça gezdir.")
    }

    private fun showStatus(text: String) {
        if (text == lastStatus) return
        lastStatus = text
        runOnUiThread { status.text = if (label.isEmpty()) text else "$label\n$text" }
    }

    private fun finishWith(result: String) {
        setResult(RESULT_OK, Intent().putExtra(RESULT_KEY, result))
        finish()
    }

    override fun onResume() {
        super.onResume()
        if (session == null) {
            if (checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(arrayOf(Manifest.permission.CAMERA), 41)
                return
            }
            try {
                when (ArCoreApk.getInstance().requestInstall(this, !installRequested)) {
                    ArCoreApk.InstallStatus.INSTALL_REQUESTED -> {
                        installRequested = true
                        return
                    }
                    else -> {}
                }
                val s = Session(this)
                val config = Config(s).apply {
                    planeFindingMode = Config.PlaneFindingMode.HORIZONTAL
                    focusMode = Config.FocusMode.AUTO
                    updateMode = Config.UpdateMode.LATEST_CAMERA_IMAGE
                }
                s.configure(config)
                session = s
            } catch (e: UnavailableDeviceNotCompatibleException) {
                finishWith("unsupported"); return
            } catch (e: UnavailableUserDeclinedInstallationException) {
                finishWith("declined"); return
            } catch (e: UnavailableArcoreNotInstalledException) {
                finishWith("not_installed"); return
            } catch (e: UnavailableApkTooOldException) {
                finishWith("arcore_old"); return
            } catch (e: UnavailableSdkTooOldException) {
                finishWith("sdk_old"); return
            } catch (e: Exception) {
                finishWith("error:${e.javaClass.simpleName}"); return
            }
        }
        try {
            session?.resume()
        } catch (e: Exception) {
            finishWith("camera_busy"); return
        }
        surface.onResume()
        geometryDirty = true
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 41 && (grantResults.isEmpty() || grantResults[0] != PackageManager.PERMISSION_GRANTED)) {
            finishWith("no_camera")
        }
    }

    override fun onPause() {
        super.onPause()
        if (session != null) {
            surface.onPause()
            session?.pause()
        }
    }

    override fun onDestroy() {
        session?.close()
        session = null
        super.onDestroy()
    }

    // ---------------------------------------------------------------- GL

    private fun compile(type: Int, src: String): Int {
        val s = GLES20.glCreateShader(type)
        GLES20.glShaderSource(s, src)
        GLES20.glCompileShader(s)
        return s
    }

    private fun program(vs: String, fs: String): Int {
        val p = GLES20.glCreateProgram()
        GLES20.glAttachShader(p, compile(GLES20.GL_VERTEX_SHADER, vs))
        GLES20.glAttachShader(p, compile(GLES20.GL_FRAGMENT_SHADER, fs))
        GLES20.glLinkProgram(p)
        return p
    }

    private fun floats(a: FloatArray): FloatBuffer =
        ByteBuffer.allocateDirect(a.size * 4).order(ByteOrder.nativeOrder()).asFloatBuffer().apply { put(a); position(0) }

    override fun onSurfaceCreated(gl: GL10?, config: EGLConfig?) {
        GLES20.glClearColor(0f, 0f, 0f, 1f)
        val tex = IntArray(1)
        GLES20.glGenTextures(1, tex, 0)
        bgTexture = tex[0]
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, bgTexture)
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE)
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE)
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR)
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR)

        bgProgram = program(
            "attribute vec4 aPos; attribute vec2 aUv; varying vec2 vUv;" +
                "void main(){ gl_Position = aPos; vUv = aUv; }",
            "#extension GL_OES_EGL_image_external : require\n" +
                "precision mediump float; varying vec2 vUv; uniform samplerExternalOES uTex;" +
                "void main(){ gl_FragColor = texture2D(uTex, vUv); }")
        boxProgram = program(
            "uniform mat4 uMvp; uniform mat4 uModel; attribute vec3 aPos; attribute vec3 aNrm; varying float vLight;" +
                "void main(){ vec3 n = normalize((uModel * vec4(aNrm, 0.0)).xyz);" +
                " vLight = 0.45 + 0.55 * max(dot(n, normalize(vec3(0.3, 1.0, 0.5))), 0.0);" +
                " gl_Position = uMvp * vec4(aPos, 1.0); }",
            "precision mediump float; uniform vec3 uColor; varying float vLight;" +
                "void main(){ gl_FragColor = vec4(uColor * vLight, 0.92); }")

        quadPos = floats(floatArrayOf(-1f, -1f, 1f, -1f, -1f, 1f, 1f, 1f))
        quadUv = floats(FloatArray(8))
        cube = floats(unitCube())
        session?.setCameraTextureName(bgTexture)
    }

    override fun onSurfaceChanged(gl: GL10?, width: Int, height: Int) {
        viewportW = width
        viewportH = height
        GLES20.glViewport(0, 0, width, height)
        geometryDirty = true
    }

    @Suppress("DEPRECATION")
    private fun displayRotation(): Int = (getSystemService(WINDOW_SERVICE) as WindowManager).defaultDisplay.rotation

    override fun onDrawFrame(gl: GL10?) {
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT or GLES20.GL_DEPTH_BUFFER_BIT)
        val s = session ?: return
        if (geometryDirty) {
            s.setDisplayGeometry(displayRotation(), viewportW, viewportH)
            geometryDirty = false
        }
        s.setCameraTextureName(bgTexture)
        val frame: Frame = try {
            s.update()
        } catch (e: Exception) {
            return
        }
        drawBackground(frame)
        val camera = frame.camera
        if (camera.trackingState != TrackingState.TRACKING) {
            showStatus("Görüntü takip edilemiyor: daha aydınlık bir yerde telefonu yavaşça gezdir.")
            return
        }

        handleTap(frame)

        val floorFound = s.getAllTrackables(Plane::class.java).any {
            it.trackingState == TrackingState.TRACKING && it.type == Plane.Type.HORIZONTAL_UPWARD_FACING
        }
        val a = anchor
        if (a == null) {
            showStatus(if (floorFound) "Zemini buldum. Dolabın duracağı yere dokun." else "Zemini bulmam için telefonu yavaşça gezdir.")
            return
        }
        if (a.trackingState != TrackingState.TRACKING) {
            showStatus("Yer işaretini kaybettim; telefonu dolabın konduğu yere çevir.")
            return
        }
        if (!visible) return

        val proj = FloatArray(16)
        val view = FloatArray(16)
        camera.getProjectionMatrix(proj, 0, 0.05f, 50f)
        camera.getViewMatrix(view, 0)
        drawFurniture(a, proj, view)
        if (lastStatus.startsWith("Zemin") || lastStatus.startsWith("Yer")) {
            showStatus("Gerçek ölçüde: ${widthMm.toInt()} mm genişlik. Taşımak için başka yere dokun.")
        }
    }

    private fun handleTap(frame: Frame) {
        val tap = taps.poll() ?: return
        for (hit in frame.hitTest(tap)) {
            val t = hit.trackable
            if (t is Plane && t.type == Plane.Type.HORIZONTAL_UPWARD_FACING && t.isPoseInPolygon(hit.hitPose)) {
                anchor?.detach()
                anchor = hit.createAnchor()
                // Ön yüz kameraya baksın.
                val cam = frame.camera.pose
                val p = hit.hitPose
                yawDeg = Math.toDegrees(atan2((cam.tx() - p.tx()).toDouble(), (cam.tz() - p.tz()).toDouble())).toFloat()
                showStatus("Yerleştirdim. Gerçek ölçüde: ${widthMm.toInt()} mm genişlik. Taşımak için başka yere dokun.")
                break
            }
        }
        tap.recycle()
    }

    private fun drawBackground(frame: Frame) {
        if (frame.hasDisplayGeometryChanged()) {
            frame.transformCoordinates2d(
                Coordinates2d.OPENGL_NORMALIZED_DEVICE_COORDINATES, quadPos,
                Coordinates2d.TEXTURE_NORMALIZED, quadUv)
        }
        if (frame.timestamp == 0L) return
        GLES20.glDisable(GLES20.GL_DEPTH_TEST)
        GLES20.glDepthMask(false)
        GLES20.glUseProgram(bgProgram)
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0)
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, bgTexture)
        GLES20.glUniform1i(GLES20.glGetUniformLocation(bgProgram, "uTex"), 0)
        val aPos = GLES20.glGetAttribLocation(bgProgram, "aPos")
        val aUv = GLES20.glGetAttribLocation(bgProgram, "aUv")
        quadPos.position(0)
        quadUv.position(0)
        GLES20.glVertexAttribPointer(aPos, 2, GLES20.GL_FLOAT, false, 0, quadPos)
        GLES20.glVertexAttribPointer(aUv, 2, GLES20.GL_FLOAT, false, 0, quadUv)
        GLES20.glEnableVertexAttribArray(aPos)
        GLES20.glEnableVertexAttribArray(aUv)
        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)
        GLES20.glDisableVertexAttribArray(aPos)
        GLES20.glDisableVertexAttribArray(aUv)
        GLES20.glDepthMask(true)
    }

    private fun drawFurniture(a: Anchor, proj: FloatArray, view: FloatArray) {
        GLES20.glEnable(GLES20.GL_DEPTH_TEST)
        GLES20.glEnable(GLES20.GL_BLEND)
        GLES20.glBlendFunc(GLES20.GL_SRC_ALPHA, GLES20.GL_ONE_MINUS_SRC_ALPHA)
        GLES20.glUseProgram(boxProgram)
        val uMvp = GLES20.glGetUniformLocation(boxProgram, "uMvp")
        val uModel = GLES20.glGetUniformLocation(boxProgram, "uModel")
        val uColor = GLES20.glGetUniformLocation(boxProgram, "uColor")
        val aPos = GLES20.glGetAttribLocation(boxProgram, "aPos")
        val aNrm = GLES20.glGetAttribLocation(boxProgram, "aNrm")
        cube.position(0)
        GLES20.glVertexAttribPointer(aPos, 3, GLES20.GL_FLOAT, false, 24, cube)
        cube.position(3)
        GLES20.glVertexAttribPointer(aNrm, 3, GLES20.GL_FLOAT, false, 24, cube)
        GLES20.glEnableVertexAttribArray(aPos)
        GLES20.glEnableVertexAttribArray(aNrm)

        val anchorM = FloatArray(16)
        a.pose.toMatrix(anchorM, 0)
        val base = FloatArray(16)
        Matrix.rotateM(anchorM, 0, yawDeg, 0f, 1f, 0f)
        System.arraycopy(anchorM, 0, base, 0, 16)
        val vp = FloatArray(16)
        Matrix.multiplyMM(vp, 0, proj, 0, view, 0)
        val model = FloatArray(16)
        val mvp = FloatArray(16)
        val front = FRONT_COLORS[colorIndex].second
        val body = floatArrayOf(0.85f, 0.84f, 0.80f)
        val back = floatArrayOf(0.70f, 0.68f, 0.64f)
        val n = boxes.size / 6
        for (i in 0 until n) {
            val o = i * 6
            // mm → m; köşe sol-alt-arka → modelin ortası (x, z) zemine oturur (y = 0).
            val x = (boxes[o] - widthMm / 2f) / 1000f
            val y = boxes[o + 1] / 1000f
            val z = (boxes[o + 2] - depthMm / 2f) / 1000f
            val sx = boxes[o + 3] / 1000f
            val sy = boxes[o + 4] / 1000f
            val sz = boxes[o + 5] / 1000f
            System.arraycopy(base, 0, model, 0, 16)
            Matrix.translateM(model, 0, x, y, z)
            Matrix.scaleM(model, 0, sx, sy, sz)
            Matrix.multiplyMM(mvp, 0, vp, 0, model, 0)
            val c = when (boards.getOrElse(i) { 0 }) { 1 -> front; 2 -> back; else -> body }
            GLES20.glUniformMatrix4fv(uMvp, 1, false, mvp, 0)
            GLES20.glUniformMatrix4fv(uModel, 1, false, model, 0)
            GLES20.glUniform3f(uColor, c[0], c[1], c[2])
            GLES20.glDrawArrays(GLES20.GL_TRIANGLES, 0, 36)
        }
        GLES20.glDisableVertexAttribArray(aPos)
        GLES20.glDisableVertexAttribArray(aNrm)
        GLES20.glDisable(GLES20.GL_BLEND)
    }

    /** 0..1 birim küp: 36 köşe, her biri konum + normal. */
    private fun unitCube(): FloatArray {
        val faces = arrayOf(
            // normal, dört köşe
            floatArrayOf(0f, 0f, 1f, 0f, 0f, 1f, 1f, 0f, 1f, 1f, 1f, 1f, 0f, 1f, 1f),
            floatArrayOf(0f, 0f, -1f, 1f, 0f, 0f, 0f, 0f, 0f, 0f, 1f, 0f, 1f, 1f, 0f),
            floatArrayOf(1f, 0f, 0f, 1f, 0f, 1f, 1f, 0f, 0f, 1f, 1f, 0f, 1f, 1f, 1f),
            floatArrayOf(-1f, 0f, 0f, 0f, 0f, 0f, 0f, 0f, 1f, 0f, 1f, 1f, 0f, 1f, 0f),
            floatArrayOf(0f, 1f, 0f, 0f, 1f, 1f, 1f, 1f, 1f, 1f, 1f, 0f, 0f, 1f, 0f),
            floatArrayOf(0f, -1f, 0f, 0f, 0f, 0f, 1f, 0f, 0f, 1f, 0f, 1f, 0f, 0f, 1f),
        )
        val out = ArrayList<Float>(36 * 6)
        for (f in faces) {
            val nx = f[0]; val ny = f[1]; val nz = f[2]
            val v = { k: Int -> floatArrayOf(f[3 + k * 3], f[4 + k * 3], f[5 + k * 3]) }
            for (k in intArrayOf(0, 1, 2, 0, 2, 3)) {
                val p = v(k)
                out.add(p[0]); out.add(p[1]); out.add(p[2]); out.add(nx); out.add(ny); out.add(nz)
            }
        }
        return out.toFloatArray()
    }
}
