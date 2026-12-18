package com.example.monoton

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.AudioAttributes
import android.media.MediaMetadata
import android.media.MediaPlayer
import android.media.PlaybackParams
import android.media.audiofx.BassBoost
import android.media.audiofx.EnvironmentalReverb
import android.media.audiofx.Equalizer
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

class MainActivity : FlutterActivity() {
    private val permChannelName = "monoton/permissions"
    private val fxChannelName = "monoton/audiofx"
    private val reqCode = 9042
    private var pendingPermResult: MethodChannel.Result? = null

    private val notifChannelId = "monoton_playback_channel"
    private val notifId = 7701
    private val actionPrev = "com.example.monoton.ACTION_PREV"
    private val actionToggle = "com.example.monoton.ACTION_TOGGLE"
    private val actionNext = "com.example.monoton.ACTION_NEXT"

    private var fxChannel: MethodChannel? = null
    private var mediaPlayer: MediaPlayer? = null
    private var mediaSession: MediaSession? = null
    private var reverbFx: EnvironmentalReverb? = null
    private var bassFx: BassBoost? = null
    private var eqFx: Equalizer? = null

    private var currentSpeed: Float = 1.0f
    private var currentTapePitch: Boolean = true
    private var currentReverb: Boolean = false
    private var currentBass: Boolean = false
    private var currentVolume: Float = 0.9f
    private val eqGains = FloatArray(5) { 0f }

    private var currentTitle: String = "Monoton"
    private var currentArtist: String = "Local & Voice Audio"
    private var currentAlbum: String = "Monoton"
    private var currentArtBitmap: Bitmap? = null
    private var isMediaReceiverRegistered = false

    private val mediaActionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                actionPrev -> fxChannel?.invokeMethod("onMediaAction", "prev")
                actionNext -> fxChannel?.invokeMethod("onMediaAction", "next")
                actionToggle -> togglePlayPauseFromNotification()
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private val posRunnable = object : Runnable {
        override fun run() {
            val mp = mediaPlayer
            if (mp != null) {
                try {
                    if (mp.isPlaying) {
                        fxChannel?.invokeMethod(
                            "onPosition",
                            mapOf(
                                "positionMs" to mp.currentPosition,
                                "durationMs" to mp.duration.coerceAtLeast(0)
                            )
                        )
                    }
                } catch (_: Exception) {}
            }
            handler.postDelayed(this, 250)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initMediaSessionAndNotification()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, permChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestAudioPermission" -> handleRequestAudioPermission(result)
                    "hasFullStoragePermission" -> {
                        val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            Environment.isExternalStorageManager()
                        } else {
                            true
                        }
                        result.success(granted)
                    }
                    "requestFullStoragePermission" -> handleRequestFullStoragePermission(result)
                    "scanMediaStoreAudio" -> handleScanMediaStoreAudio(result)
                    else -> result.notImplemented()
                }
            }

        fxChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, fxChannelName)
        fxChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "play" -> {
                    val source = call.argument<String>("source") ?: ""
                    currentTitle = call.argument<String>("title") ?: "Monoton"
                    currentArtist = call.argument<String>("artist") ?: "Local Audio"
                    currentAlbum = call.argument<String>("album") ?: "Monoton"
                    val artBytes = call.argument<ByteArray>("artworkBytes")
                    currentArtBitmap = if (artBytes != null && artBytes.isNotEmpty()) {
                        BitmapFactory.decodeByteArray(artBytes, 0, artBytes.size)
                    } else {
                        null
                    }
                    currentSpeed = (call.argument<Double>("speed") ?: 1.0).toFloat()
                    currentTapePitch = call.argument<Boolean>("tapePitch") ?: true
                    currentReverb = call.argument<Boolean>("reverb") ?: false
                    currentBass = call.argument<Boolean>("bassBoost") ?: false
                    currentVolume = (call.argument<Double>("volume") ?: 0.9).toFloat()
                    playNative(source)
                    result.success(true)
                }
                "pause" -> {
                    try {
                        if (mediaPlayer?.isPlaying == true) {
                            mediaPlayer?.pause()
                            fxChannel?.invokeMethod("onState", false)
                            updateMediaNotification(isPlaying = false)
                        }
                    } catch (_: Exception) {}
                    result.success(true)
                }
                "resume" -> {
                    try {
                        mediaPlayer?.start()
                        applySpeedAndPitch()
                        fxChannel?.invokeMethod("onState", true)
                        updateMediaNotification(isPlaying = true)
                    } catch (_: Exception) {}
                    result.success(true)
                }
                "stop" -> {
                    releasePlayer()
                    fxChannel?.invokeMethod("onState", false)
                    cancelMediaNotification()
                    result.success(true)
                }
                "seekTo" -> {
                    val ms = call.argument<Int>("ms") ?: 0
                    try {
                        mediaPlayer?.seekTo(ms)
                        updateMediaNotification(isPlaying = mediaPlayer?.isPlaying == true)
                    } catch (_: Exception) {}
                    result.success(true)
                }
                "setVolume" -> {
                    currentVolume = (call.argument<Double>("volume") ?: 0.9).toFloat()
                    try {
                        mediaPlayer?.setVolume(currentVolume, currentVolume)
                    } catch (_: Exception) {}
                    result.success(true)
                }
                "setSpeedAndPitch" -> {
                    currentSpeed = (call.argument<Double>("speed") ?: 1.0).toFloat()
                    currentTapePitch = call.argument<Boolean>("tapePitch") ?: true
                    applySpeedAndPitch()
                    updateMediaNotification(isPlaying = mediaPlayer?.isPlaying == true)
                    result.success(true)
                }
                "setReverb" -> {
                    currentReverb = call.argument<Boolean>("enabled") ?: false
                    applyAudioEffects()
                    result.success(true)
                }
                "setBassBoost" -> {
                    currentBass = call.argument<Boolean>("enabled") ?: false
                    applyAudioEffects()
                    result.success(true)
                }
                "setEqBand" -> {
                    val idx = call.argument<Int>("index") ?: 0
                    val gain = (call.argument<Double>("gainDb") ?: 0.0).toFloat()
                    if (idx in 0..4) {
                        eqGains[idx] = gain
                        applyAudioEffects()
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        handler.post(posRunnable)
    }

    private fun handleRequestFullStoragePermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            if (Environment.isExternalStorageManager()) {
                result.success(true)
                return
            }
            try {
                val intent = Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION).apply {
                    data = Uri.parse("package:$packageName")
                }
                startActivity(intent)
                result.success(true)
            } catch (_: Exception) {
                try {
                    startActivity(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }
        } else {
            result.success(true)
        }
    }

    private fun handleScanMediaStoreAudio(result: MethodChannel.Result) {
        Thread {
            val tracks = mutableListOf<Map<String, Any>>()
            try {
                val uri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
                val projection = arrayOf(
                    MediaStore.Audio.Media._ID,
                    MediaStore.Audio.Media.TITLE,
                    MediaStore.Audio.Media.ARTIST,
                    MediaStore.Audio.Media.ALBUM,
                    MediaStore.Audio.Media.DURATION,
                    MediaStore.Audio.Media.DATA,
                    MediaStore.Audio.Media.MIME_TYPE,
                    MediaStore.Audio.Media.SIZE,
                    MediaStore.Audio.Media.IS_MUSIC
                )
                val sortOrder = "${MediaStore.Audio.Media.DATE_ADDED} DESC"
                contentResolver.query(uri, projection, null, null, sortOrder)?.use { cursor ->
                    val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
                    val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
                    val artistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
                    val albumCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
                    val durCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
                    val dataCol = cursor.getColumnIndex(MediaStore.Audio.Media.DATA)
                    val mimeCol = cursor.getColumnIndex(MediaStore.Audio.Media.MIME_TYPE)
                    val sizeCol = cursor.getColumnIndex(MediaStore.Audio.Media.SIZE)
                    val isMusicCol = cursor.getColumnIndex(MediaStore.Audio.Media.IS_MUSIC)

                    while (cursor.moveToNext()) {
                        val id = cursor.getLong(idCol)
                        val rawTitle = cursor.getString(titleCol) ?: ""
                        val rawArtist = cursor.getString(artistCol) ?: ""
                        val rawAlbum = cursor.getString(albumCol) ?: ""
                        val durationMs = cursor.getLong(durCol).coerceAtLeast(0L)
                        val filePath = if (dataCol >= 0) (cursor.getString(dataCol) ?: "") else ""
                        val mime = if (mimeCol >= 0) (cursor.getString(mimeCol) ?: "") else ""
                        val size = if (sizeCol >= 0) cursor.getLong(sizeCol) else 0L
                        val isMusic = if (isMusicCol >= 0) cursor.getInt(isMusicCol) else 1

                        val lowerPath = filePath.lowercase(Locale.US)
                        val inAudioFolder = lowerPath.contains("/music/") ||
                            lowerPath.contains("/download/") ||
                            lowerPath.contains("/downloads/") ||
                            lowerPath.contains("/monoton/") ||
                            lowerPath.contains("/audio/")

                        if (isMusic == 0 && !inAudioFolder && durationMs in 1..11999 && size < 80000L) {
                            continue
                        }
                        if (lowerPath.contains("/ringtones/") || lowerPath.contains("/notifications/") || lowerPath.contains("/alarms/")) {
                            continue
                        }

                        val contentUri = ContentUris.withAppendedId(uri, id).toString()
                        val readablePath = if (filePath.isNotEmpty() && File(filePath).canRead()) filePath else ""
                        val playSource = if (readablePath.isNotEmpty()) readablePath else contentUri

                        val cleanArtist = if (rawArtist.isBlank() || rawArtist == "<unknown>") "Perangkat Lokal" else rawArtist
                        val cleanAlbum = if (rawAlbum.isBlank() || rawAlbum == "<unknown>") "Musik Perangkat" else rawAlbum
                        val fallbackTitle = if (filePath.isNotEmpty()) {
                            File(filePath).nameWithoutExtension
                        } else {
                            "Track #$id"
                        }
                        val cleanTitle = if (rawTitle.isBlank()) fallbackTitle else rawTitle

                        val extBadge = when {
                            lowerPath.endsWith(".flac") || mime.contains("flac") -> "FLAC"
                            lowerPath.endsWith(".wav") || mime.contains("wav") -> "WAV"
                            lowerPath.endsWith(".m4a") || mime.contains("mp4") || mime.contains("aac") -> "M4A"
                            lowerPath.endsWith(".ogg") || mime.contains("ogg") -> "OGG"
                            else -> "MP3"
                        }

                        tracks.add(
                            mapOf(
                                "id" to "ms_$id",
                                "title" to cleanTitle,
                                "artist" to cleanArtist,
                                "album" to cleanAlbum,
                                "durationMs" to durationMs,
                                "path" to readablePath,
                                "playSource" to playSource,
                                "badge" to extBadge
                            )
                        )
                        if (tracks.size >= 400) break
                    }
                }
            } catch (_: Exception) {}
            handler.post {
                result.success(tracks)
            }
        }.start()
    }

    private fun initMediaSessionAndNotification() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val ch = NotificationChannel(
                notifChannelId,
                "Monoton Music Player",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Kontrol pemutar musik Monoton di notifikasi"
                setShowBadge(false)
            }
            nm.createNotificationChannel(ch)
        }

        mediaSession = MediaSession(this, "MonotonMediaSession").apply {
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() {
                    togglePlayPauseFromNotification(forcePlay = true)
                }
                override fun onPause() {
                    togglePlayPauseFromNotification(forcePause = true)
                }
                override fun onSkipToNext() {
                    fxChannel?.invokeMethod("onMediaAction", "next")
                }
                override fun onSkipToPrevious() {
                    fxChannel?.invokeMethod("onMediaAction", "prev")
                }
                override fun onSeekTo(pos: Long) {
                    try {
                        mediaPlayer?.seekTo(pos.toInt())
                        updateMediaNotification(isPlaying = mediaPlayer?.isPlaying == true)
                    } catch (_: Exception) {}
                }
            })
            isActive = true
        }

        if (!isMediaReceiverRegistered) {
            val filter = IntentFilter().apply {
                addAction(actionPrev)
                addAction(actionToggle)
                addAction(actionNext)
            }
            if (Build.VERSION.SDK_INT >= 33) {
                registerReceiver(mediaActionReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                registerReceiver(mediaActionReceiver, filter)
            }
            isMediaReceiverRegistered = true
        }
    }

    private fun togglePlayPauseFromNotification(forcePlay: Boolean = false, forcePause: Boolean = false) {
        val mp = mediaPlayer ?: return
        try {
            if (forcePause || (!forcePlay && mp.isPlaying)) {
                if (mp.isPlaying) mp.pause()
                fxChannel?.invokeMethod("onState", false)
                updateMediaNotification(isPlaying = false)
            } else {
                mp.start()
                applySpeedAndPitch()
                fxChannel?.invokeMethod("onState", true)
                updateMediaNotification(isPlaying = true)
            }
        } catch (_: Exception) {}
    }

    private fun updateMediaNotification(isPlaying: Boolean) {
        val session = mediaSession ?: return
        val mp = mediaPlayer
        val durationMs = try { (mp?.duration ?: 0).toLong().coerceAtLeast(0L) } catch (_: Exception) { 0L }
        val positionMs = try { (mp?.currentPosition ?: 0).toLong().coerceAtLeast(0L) } catch (_: Exception) { 0L }

        val metaBuilder = MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, currentTitle)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, currentArtist)
            .putString(MediaMetadata.METADATA_KEY_ALBUM, currentAlbum)
            .putLong(MediaMetadata.METADATA_KEY_DURATION, durationMs)
        if (currentArtBitmap != null) {
            metaBuilder.putBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART, currentArtBitmap)
        }
        session.setMetadata(metaBuilder.build())

        val actions = PlaybackState.ACTION_PLAY or
            PlaybackState.ACTION_PAUSE or
            PlaybackState.ACTION_PLAY_PAUSE or
            PlaybackState.ACTION_SKIP_TO_NEXT or
            PlaybackState.ACTION_SKIP_TO_PREVIOUS or
            PlaybackState.ACTION_SEEK_TO

        val pbState = PlaybackState.Builder()
            .setActions(actions)
            .setState(
                if (isPlaying) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                positionMs,
                if (isPlaying) currentSpeed else 0f
            )
            .build()
        session.setPlaybackState(pbState)

        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val openAppIntent = (packageManager.getLaunchIntentForPackage(packageName)
            ?: Intent(this, MainActivity::class.java)).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentPi = PendingIntent.getActivity(this, 0, openAppIntent, piFlags)

        val prevPi = PendingIntent.getBroadcast(this, 1, Intent(actionPrev).setPackage(packageName), piFlags)
        val togglePi = PendingIntent.getBroadcast(this, 2, Intent(actionToggle).setPackage(packageName), piFlags)
        val nextPi = PendingIntent.getBroadcast(this, 3, Intent(actionNext).setPackage(packageName), piFlags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, notifChannelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val playPauseIcon = if (isPlaying) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play
        val playPauseLabel = if (isPlaying) "Jeda" else "Putar"

        builder
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setContentTitle(currentTitle)
            .setContentText(currentArtist)
            .setSubText(
                if (currentSpeed < 0.98f) {
                    String.format(Locale.US, "Slowed %.2fx", currentSpeed)
                } else {
                    "Monoton"
                }
            )
            .setContentIntent(contentPi)
            .setOngoing(isPlaying)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(Notification.Action.Builder(android.R.drawable.ic_media_previous, "Prev", prevPi).build())
            .addAction(Notification.Action.Builder(playPauseIcon, playPauseLabel, togglePi).build())
            .addAction(Notification.Action.Builder(android.R.drawable.ic_media_next, "Next", nextPi).build())
            .setStyle(
                Notification.MediaStyle()
                    .setMediaSession(session.sessionToken)
                    .setShowActionsInCompactView(0, 1, 2)
            )

        if (currentArtBitmap != null) {
            builder.setLargeIcon(currentArtBitmap)
        }

        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(notifId, builder.build())
        } catch (_: Exception) {}
    }

    private fun cancelMediaNotification() {
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(notifId)
        } catch (_: Exception) {}
    }

    private fun playNative(source: String) {
        releasePlayer()
        if (source.isEmpty()) return

        val mp = MediaPlayer()
        mediaPlayer = mp
        mp.setAudioAttributes(
            AudioAttributes.Builder()
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .build()
        )
        try {
            if (source.startsWith("content://")) {
                mp.setDataSource(this, Uri.parse(source))
            } else {
                mp.setDataSource(source)
            }
            mp.setOnPreparedListener { prepared ->
                prepared.setVolume(currentVolume, currentVolume)
                setupAudioEffects(prepared.audioSessionId)
                prepared.start()
                applySpeedAndPitch()
                fxChannel?.invokeMethod("onState", true)
                fxChannel?.invokeMethod(
                    "onPosition",
                    mapOf("positionMs" to 0, "durationMs" to prepared.duration.coerceAtLeast(0))
                )
                updateMediaNotification(isPlaying = true)
            }
            mp.setOnCompletionListener {
                fxChannel?.invokeMethod("onState", false)
                fxChannel?.invokeMethod("onComplete", null)
            }
            mp.setOnErrorListener { _, _, _ ->
                fxChannel?.invokeMethod("onState", false)
                true
            }
            mp.prepareAsync()
        } catch (_: Exception) {
            releasePlayer()
        }
    }

    private fun applySpeedAndPitch() {
        val mp = mediaPlayer ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                val params = mp.playbackParams ?: PlaybackParams()
                val safeSpeed = currentSpeed.coerceIn(0.25f, 2.0f)
                params.speed = safeSpeed
                params.pitch = if (currentTapePitch) safeSpeed else 1.0f
                mp.playbackParams = params
            } catch (_: Exception) {}
        }
    }

    private fun setupAudioEffects(sessionId: Int) {
        try {
            reverbFx = EnvironmentalReverb(0, sessionId).apply {
                roomLevel = -200
                roomHFLevel = -1200
                decayTime = 2400
                decayHFRatio = 650
                reflectionsLevel = -900
                reflectionsDelay = 22
                reverbLevel = -350
                reverbDelay = 35
                diffusion = 850
                density = 850
            }
        } catch (_: Exception) {
            reverbFx = null
        }

        try {
            bassFx = BassBoost(0, sessionId).apply {
                if (strengthSupported) setStrength(600.toShort())
            }
        } catch (_: Exception) {
            bassFx = null
        }

        try {
            eqFx = Equalizer(0, sessionId)
        } catch (_: Exception) {
            eqFx = null
        }

        applyAudioEffects()
    }

    private fun applyAudioEffects() {
        try { reverbFx?.enabled = currentReverb } catch (_: Exception) {}
        try { bassFx?.enabled = currentBass } catch (_: Exception) {}
        try {
            val eq = eqFx
            if (eq != null) {
                eq.enabled = true
                val bands = eq.numberOfBands.toInt()
                val range = eq.bandLevelRange
                val minLvl = range[0].toFloat()
                val maxLvl = range[1].toFloat()
                for (i in 0 until minOf(bands, 5)) {
                    val milliDb = (eqGains[i] * 100f).coerceIn(minLvl, maxLvl)
                    eq.setBandLevel(i.toShort(), milliDb.toInt().toShort())
                }
            }
        } catch (_: Exception) {}
    }

    private fun releasePlayer() {
        try { reverbFx?.release() } catch (_: Exception) {}
        try { bassFx?.release() } catch (_: Exception) {}
        try { eqFx?.release() } catch (_: Exception) {}
        reverbFx = null
        bassFx = null
        eqFx = null
        try {
            mediaPlayer?.stop()
        } catch (_: Exception) {}
        try {
            mediaPlayer?.release()
        } catch (_: Exception) {}
        mediaPlayer = null
    }

    private fun handleRequestAudioPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            result.success(true)
            return
        }
        val permsToRequest = mutableListOf<String>()
        val audioPerm = if (Build.VERSION.SDK_INT >= 33) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }
        if (ContextCompat.checkSelfPermission(this, audioPerm) != PackageManager.PERMISSION_GRANTED) {
            permsToRequest.add(audioPerm)
        }
        if (Build.VERSION.SDK_INT >= 33 &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            permsToRequest.add(Manifest.permission.POST_NOTIFICATIONS)
        }
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            permsToRequest.add(Manifest.permission.RECORD_AUDIO)
        }
        if (permsToRequest.isEmpty()) {
            result.success(true)
            return
        }
        pendingPermResult = result
        ActivityCompat.requestPermissions(this, permsToRequest.toTypedArray(), reqCode)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == reqCode) {
            val audioPerm = if (Build.VERSION.SDK_INT >= 33) {
                Manifest.permission.READ_MEDIA_AUDIO
            } else {
                Manifest.permission.READ_EXTERNAL_STORAGE
            }
            val granted = ContextCompat.checkSelfPermission(this, audioPerm) == PackageManager.PERMISSION_GRANTED
            pendingPermResult?.success(granted)
            pendingPermResult = null
        }
    }

    override fun onDestroy() {
        handler.removeCallbacks(posRunnable)
        if (isMediaReceiverRegistered) {
            try { unregisterReceiver(mediaActionReceiver) } catch (_: Exception) {}
            isMediaReceiverRegistered = false
        }
        cancelMediaNotification()
        try { mediaSession?.release() } catch (_: Exception) {}
        releasePlayer()
        super.onDestroy()
    }
}
