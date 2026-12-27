package com.alphawolfgoals.awg_flutter_client_portal

import android.Manifest
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaRecorder
import android.media.audiofx.AcousticEchoCanceler
import android.media.audiofx.NoiseSuppressor
import android.os.Handler
import android.os.Looper
import android.util.Base64
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.concurrent.thread

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val METHOD_CHANNEL = "com.alphawolfgoals.awg/voice_audio"
        private const val EVENT_CHANNEL = "com.alphawolfgoals.awg/voice_audio_stream"
        private const val REQUEST_RECORD_AUDIO = 4102
        private const val INPUT_RATE = 16000
        private const val OUTPUT_RATE = 24000
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var eventSink: EventChannel.EventSink? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    // Live bidirectional audio state
    private val isCapturing = AtomicBoolean(false)
    private val isMuted = AtomicBoolean(false)
    private var liveRecord: AudioRecord? = null
    private var aec: AcousticEchoCanceler? = null
    private var noiseSuppressor: NoiseSuppressor? = null
    private var captureThread: Thread? = null

    private var audioTrack: AudioTrack? = null
    private val trackLock = Any()
    private val playbackExecutor = Executors.newSingleThreadExecutor()

    // Dictation state
    private val isDictating = AtomicBoolean(false)
    private var dictRecord: AudioRecord? = null
    private var dictThread: Thread? = null
    private var dictBuffer: ByteArrayOutputStream? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "ensurePermission" -> handleEnsurePermission(result)
                    "startCapture" -> {
                        try {
                            startLiveAudio()
                            result.success(true)
                        } catch (e: Exception) {
                            stopLiveAudio()
                            result.error("AUDIO_CAPTURE_ERROR", e.message ?: "Failed to start microphone capture", null)
                        }
                    }
                    "playPcm24k" -> {
                        val b64 = call.argument<String>("data")
                        if (!b64.isNullOrEmpty()) {
                            playPcm24k(b64)
                        }
                        result.success(null)
                    }
                    "flushPlayback" -> {
                        flushPlayback()
                        result.success(null)
                    }
                    "setMuted" -> {
                        val muted = call.argument<Boolean>("muted") ?: false
                        isMuted.set(muted)
                        result.success(null)
                    }
                    "stopCapture" -> {
                        stopLiveAudio()
                        result.success(null)
                    }
                    "startDictation" -> {
                        try {
                            startDictation()
                            result.success(true)
                        } catch (e: Exception) {
                            cancelDictation()
                            result.error("DICTATION_ERROR", e.message ?: "Failed to start dictation", null)
                        }
                    }
                    "stopDictation" -> {
                        val payload = stopDictation()
                        result.success(payload)
                    }
                    "cancelDictation" -> {
                        cancelDictation()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasRecordAudioPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun handleEnsurePermission(result: MethodChannel.Result) {
        if (hasRecordAudioPermission()) {
            result.success(true)
            return
        }
        pendingPermissionResult?.success(false)
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.RECORD_AUDIO),
            REQUEST_RECORD_AUDIO
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_RECORD_AUDIO) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    private fun startLiveAudio() {
        if (!hasRecordAudioPermission()) {
            throw IllegalStateException("Microphone permission not granted")
        }
        stopLiveAudio()
        isMuted.set(false)

        val minRecBuf = AudioRecord.getMinBufferSize(
            INPUT_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        val recBufSize = maxOf(minRecBuf * 2, 4096)

        val record = try {
            AudioRecord(
                MediaRecorder.AudioSource.VOICE_COMMUNICATION,
                INPUT_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                recBufSize
            )
        } catch (_: Throwable) {
            AudioRecord(
                MediaRecorder.AudioSource.MIC,
                INPUT_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                recBufSize
            )
        }

        if (record.state != AudioRecord.STATE_INITIALIZED) {
            record.release()
            throw IllegalStateException("Android AudioRecord failed to initialize")
        }
        liveRecord = record

        try {
            if (AcousticEchoCanceler.isAvailable()) {
                aec = AcousticEchoCanceler.create(record.audioSessionId)?.apply { enabled = true }
            }
        } catch (_: Throwable) {}

        try {
            if (NoiseSuppressor.isAvailable()) {
                noiseSuppressor = NoiseSuppressor.create(record.audioSessionId)?.apply { enabled = true }
            }
        } catch (_: Throwable) {}

        val minPlayBuf = AudioTrack.getMinBufferSize(
            OUTPUT_RATE,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        val playBufSize = maxOf(minPlayBuf * 2, 4096)

        val track = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(OUTPUT_RATE)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build()
            )
            .setTransferMode(AudioTrack.MODE_STREAM)
            .setBufferSizeInBytes(playBufSize)
            .build()

        synchronized(trackLock) {
            audioTrack = track
            track.play()
        }

        isCapturing.set(true)
        record.startRecording()

        captureThread = thread(start = true, name = "AwgLiveMicCapture") {
            val buf = ByteArray(2048) // 1024 PCM16 samples (~64ms at 16 kHz)
            while (isCapturing.get()) {
                val read = try {
                    record.read(buf, 0, buf.size)
                } catch (_: Throwable) {
                    -1
                }
                if (read > 0 && !isMuted.get()) {
                    val b64 = Base64.encodeToString(buf, 0, read, Base64.NO_WRAP)
                    mainHandler.post {
                        if (isCapturing.get()) {
                            eventSink?.success(b64)
                        }
                    }
                }
            }
        }
    }

    private fun playPcm24k(b64: String) {
        playbackExecutor.execute {
            try {
                val bytes = Base64.decode(b64, Base64.DEFAULT)
                synchronized(trackLock) {
                    val track = audioTrack ?: return@execute
                    if (track.playState != AudioTrack.PLAYSTATE_PLAYING) {
                        track.play()
                    }
                    track.write(bytes, 0, bytes.size, AudioTrack.WRITE_BLOCKING)
                }
            } catch (_: Throwable) {}
        }
    }

    private fun flushPlayback() {
        playbackExecutor.execute {
            synchronized(trackLock) {
                val track = audioTrack ?: return@execute
                try {
                    track.pause()
                    track.flush()
                    track.play()
                } catch (_: Throwable) {}
            }
        }
    }

    private fun stopLiveAudio() {
        isCapturing.set(false)
        try {
            captureThread?.join(250)
        } catch (_: InterruptedException) {}
        captureThread = null

        try { aec?.release() } catch (_: Throwable) {}
        aec = null
        try { noiseSuppressor?.release() } catch (_: Throwable) {}
        noiseSuppressor = null

        try {
            liveRecord?.stop()
        } catch (_: Throwable) {}
        try {
            liveRecord?.release()
        } catch (_: Throwable) {}
        liveRecord = null

        synchronized(trackLock) {
            try { audioTrack?.pause() } catch (_: Throwable) {}
            try { audioTrack?.flush() } catch (_: Throwable) {}
            try { audioTrack?.release() } catch (_: Throwable) {}
            audioTrack = null
        }
    }

    private fun startDictation() {
        if (!hasRecordAudioPermission()) {
            throw IllegalStateException("Microphone permission not granted")
        }
        cancelDictation()

        val minBuf = AudioRecord.getMinBufferSize(
            INPUT_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        val recBufSize = maxOf(minBuf * 2, 4096)

        val record = AudioRecord(
            MediaRecorder.AudioSource.MIC,
            INPUT_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
            recBufSize
        )
        if (record.state != AudioRecord.STATE_INITIALIZED) {
            record.release()
            throw IllegalStateException("Microphone recorder failed to initialize")
        }

        dictRecord = record
        val out = ByteArrayOutputStream()
        dictBuffer = out
        isDictating.set(true)
        record.startRecording()

        dictThread = thread(start = true, name = "AwgDictationCapture") {
            val buf = ByteArray(2048)
            while (isDictating.get()) {
                val read = try {
                    record.read(buf, 0, buf.size)
                } catch (_: Throwable) {
                    -1
                }
                if (read > 0) {
                    synchronized(out) {
                        out.write(buf, 0, read)
                    }
                }
            }
        }
    }

    private fun stopDictation(): Map<String, String> {
        isDictating.set(false)
        try {
            dictThread?.join(250)
        } catch (_: InterruptedException) {}
        dictThread = null

        try { dictRecord?.stop() } catch (_: Throwable) {}
        try { dictRecord?.release() } catch (_: Throwable) {}
        dictRecord = null

        val pcmBytes = dictBuffer?.let { buf ->
            synchronized(buf) { buf.toByteArray() }
        } ?: ByteArray(0)
        dictBuffer = null

        if (pcmBytes.isEmpty()) {
            return mapOf("audio_base64" to "", "mime_type" to "audio/wav")
        }
        val wav = wrapPcm16AsWav(pcmBytes, INPUT_RATE, 1, 16)
        return mapOf(
            "audio_base64" to Base64.encodeToString(wav, Base64.NO_WRAP),
            "mime_type" to "audio/wav"
        )
    }

    private fun cancelDictation() {
        isDictating.set(false)
        try {
            dictThread?.join(200)
        } catch (_: InterruptedException) {}
        dictThread = null
        try { dictRecord?.stop() } catch (_: Throwable) {}
        try { dictRecord?.release() } catch (_: Throwable) {}
        dictRecord = null
        dictBuffer = null
    }

    private fun wrapPcm16AsWav(pcm: ByteArray, sampleRate: Int, channels: Int, bitsPerSample: Int): ByteArray {
        val byteRate = sampleRate * channels * bitsPerSample / 8
        val blockAlign = (channels * bitsPerSample / 8).toShort()
        val totalDataLen = pcm.size + 36
        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        header.put("RIFF".toByteArray(Charsets.US_ASCII))
        header.putInt(totalDataLen)
        header.put("WAVE".toByteArray(Charsets.US_ASCII))
        header.put("fmt ".toByteArray(Charsets.US_ASCII))
        header.putInt(16)
        header.putShort(1.toShort()) // PCM format
        header.putShort(channels.toShort())
        header.putInt(sampleRate)
        header.putInt(byteRate)
        header.putShort(blockAlign)
        header.putShort(bitsPerSample.toShort())
        header.put("data".toByteArray(Charsets.US_ASCII))
        header.putInt(pcm.size)

        val out = ByteArray(44 + pcm.size)
        System.arraycopy(header.array(), 0, out, 0, 44)
        System.arraycopy(pcm, 0, out, 44, pcm.size)
        return out
    }

    override fun onDestroy() {
        stopLiveAudio()
        cancelDictation()
        playbackExecutor.shutdownNow()
        super.onDestroy()
    }
}
