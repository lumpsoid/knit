package io.github.lumpsoid.knit

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.DocumentsContract
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

/**
 * The `knit/file_save` channel (Dart: MethodChannelFileSavePort).
 * Dart → native: `save` opens the system "create document" picker; once the
 * user picks a location, the finished temp file is copied there in chunks on
 * a background thread, so it is never loaded into memory.
 * Native → Dart: the `save` reply is `true` (saved), `false` (cancelled) or an
 * error.
 */
class FileSaveChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, NAME)
    private var pendingResult: MethodChannel.Result? = null
    private var pendingPath: String? = null

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "save" -> save(call, result)
            else -> result.notImplemented()
        }
    }

    private fun save(call: MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("path")
        val fileName = call.argument<String>("fileName")
        val mimeType = call.argument<String>("mimeType")
        if (path == null || fileName == null || mimeType == null) {
            result.error("bad_args", "save needs path, fileName, mimeType", null)
            return
        }
        if (pendingResult != null) {
            result.error("busy", "a save is already in progress", null)
            return
        }
        pendingResult = result
        pendingPath = path
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(mimeType)
            .putExtra(Intent.EXTRA_TITLE, fileName)
        try {
            activity.startActivityForResult(intent, REQUEST_CODE)
        } catch (e: ActivityNotFoundException) {
            pendingResult = null
            pendingPath = null
            result.error("no_picker", e.message, null)
        }
    }

    /**
     * Answers the pending save from the picker's result. Returns false for
     * request codes that are not this channel's, so the activity can pass them
     * on.
     */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val result = pendingResult ?: return true
        val path = pendingPath
        pendingResult = null
        pendingPath = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null || path == null) {
            result.success(false)
            return true
        }
        Thread {
            try {
                val sink = activity.contentResolver.openOutputStream(uri, "wt")
                    ?: throw IOException("could not open the chosen location for writing")
                sink.use { out ->
                    File(path).inputStream().use { input -> input.copyTo(out, 64 * 1024) }
                }
                activity.runOnUiThread { result.success(true) }
            } catch (e: Exception) {
                runCatching { DocumentsContract.deleteDocument(activity.contentResolver, uri) }
                activity.runOnUiThread { result.error("copy_failed", e.message, null) }
            }
        }.start()
        return true
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        pendingResult?.error("disposed", "the save was interrupted", null)
        pendingResult = null
        pendingPath = null
    }

    companion object {
        const val NAME = "knit/file_save"
        const val REQUEST_CODE = 0x4b53
    }
}
