package com.example.prabhatha_vachanam

import android.Manifest
import android.content.ContentValues
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val downloadsChannelName = "prabhatha_vachanam/downloads"
    private val storagePermissionRequestCode = 4107
    private var pendingSaveRequest: SaveImageRequest? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, downloadsChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveImage" -> {
                        val fileName = call.argument<String>("fileName")
                        val bytes = call.argument<ByteArray>("bytes")

                        if (fileName.isNullOrBlank() || bytes == null) {
                            result.error(
                                "invalid_arguments",
                                "A file name and image bytes are required.",
                                null,
                            )
                            return@setMethodCallHandler
                        }

                        saveImage(fileName, bytes, result)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun saveImage(fileName: String, bytes: ByteArray, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            saveImageWithMediaStore(fileName, bytes, result)
            return
        }

        val hasPermission = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.WRITE_EXTERNAL_STORAGE,
        ) == PackageManager.PERMISSION_GRANTED

        if (hasPermission) {
            saveImageToLegacyDownloads(fileName, bytes, result)
            return
        }

        if (pendingSaveRequest != null) {
            result.error("save_in_progress", "Another image is already waiting to be saved.", null)
            return
        }

        pendingSaveRequest = SaveImageRequest(fileName, bytes, result)
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
            storagePermissionRequestCode,
        )
    }

    private fun saveImageWithMediaStore(
        fileName: String,
        bytes: ByteArray,
        result: MethodChannel.Result,
    ) {
        val resolver = applicationContext.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(
                MediaStore.Images.Media.RELATIVE_PATH,
                "${Environment.DIRECTORY_DOWNLOADS}/Vachanam",
            )
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }

        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
        if (uri == null) {
            result.error("save_failed", "Could not create the image file.", null)
            return
        }

        try {
            resolver.openOutputStream(uri)?.use { stream ->
                stream.write(bytes)
            } ?: throw IllegalStateException("Could not open the image file.")

            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            result.success("${Environment.DIRECTORY_DOWNLOADS}/Vachanam/$fileName")
        } catch (error: Exception) {
            resolver.delete(uri, null, null)
            result.error("save_failed", error.message, null)
        }
    }

    private fun saveImageToLegacyDownloads(
        fileName: String,
        bytes: ByteArray,
        result: MethodChannel.Result,
    ) {
        try {
            val directory = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
                "Vachanam",
            )
            if (!directory.exists()) {
                directory.mkdirs()
            }

            val file = File(directory, fileName)
            file.writeBytes(bytes)
            result.success(file.absolutePath)
        } catch (error: Exception) {
            result.error("save_failed", error.message, null)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)

        if (requestCode != storagePermissionRequestCode) {
            return
        }

        val request = pendingSaveRequest ?: return
        pendingSaveRequest = null

        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            saveImageToLegacyDownloads(request.fileName, request.bytes, request.result)
        } else {
            request.result.error(
                "storage_permission_denied",
                "Storage permission was denied.",
                null,
            )
        }
    }

    private data class SaveImageRequest(
        val fileName: String,
        val bytes: ByteArray,
        val result: MethodChannel.Result,
    )
}
