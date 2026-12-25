package dev.tepui.android

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.util.Log
import org.json.JSONObject

/** What the app asks for; [path] is null for a sound of the system, and [loops] below 0 for one without an end. */
data class TepSoundRequest(val id: Long, val action: String, val path: String?, val volume: Float, val loops: Int, val position: Double) {
    constructor(json: JSONObject) : this(
        json.getLong("id"), json.getString("action"), json.optStringOrNull("path"),
        json.optDouble("volume", 1.0).toFloat(), json.optInt("loops"), json.optDouble("position", 0.0),
    )
}

/** Plays the app's sounds. All on the main thread. */
internal object TepSounds {
    private val playing = HashMap<Long, MediaPlayer>()

    /** [finished] gets the id, and whether it could be played. */
    fun perform(context: Context, request: TepSoundRequest, finished: (Long, Boolean) -> Unit) {
        when (request.action) {
            "volume" -> playing[request.id]?.setVolume(request.volume, request.volume)
            "stop" -> end(request.id)
            "play" -> {
                end(request.id)
                play(context.applicationContext, request, finished)
            }
        }
    }

    private fun end(id: Long) {
        playing.remove(id)?.release()
    }

    private fun play(context: Context, request: TepSoundRequest, finished: (Long, Boolean) -> Unit) {
        fun over(isWhole: Boolean) {
            end(request.id)
            finished(request.id, isWhole)
        }
        val player = MediaPlayer()
        playing[request.id] = player
        var left = request.loops
        runCatching {
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(if (request.path == null) AudioAttributes.USAGE_ASSISTANCE_SONIFICATION else AudioAttributes.USAGE_MEDIA)
                    .build(),
            )
            if (request.path != null) {
                player.setDataSource(request.path)
            } else {
                // Android has one short sound that the person chose, and none with names.
                val uri: Uri = RingtoneManager.getActualDefaultRingtoneUri(context, RingtoneManager.TYPE_NOTIFICATION)
                    ?: error("The person chose silence.")
                player.setDataSource(context, uri)
            }
            player.setVolume(request.volume, request.volume)
            player.isLooping = left < 0
            player.setOnPreparedListener {
                if (request.position > 0) it.seekTo((request.position * 1000).toInt())
                it.start()
            }
            player.setOnCompletionListener {
                if (left > 0) {
                    left -= 1
                    it.start()
                } else {
                    over(true)
                }
            }
            player.setOnErrorListener { _, what, extra ->
                Log.w("TepUI", "A sound can't be played: $what, $extra")
                over(false)
                true
            }
            player.prepareAsync()
        }.onFailure {
            Log.w("TepUI", "A sound can't be played", it)
            // Not at once: the app is still being told that it plays.
            android.os.Handler(android.os.Looper.getMainLooper()).post { if (playing[request.id] === player) over(false) }
        }
    }
}
