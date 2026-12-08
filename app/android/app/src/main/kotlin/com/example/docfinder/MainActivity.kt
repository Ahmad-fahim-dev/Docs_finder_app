package com.example.docfinder

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.Settings
import android.provider.OpenableColumns
import android.os.storage.StorageManager
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.chaquo.python.Python
import com.chaquo.python.android.AndroidPlatform
import java.io.File
import java.security.MessageDigest
import java.util.ArrayDeque
import java.util.UUID
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "com.example.docfinder/documents"
    private val folderRequestCode = 27104
    private val allFilesAccessRequestCode = 27105
    private val scanExecutor = Executors.newSingleThreadExecutor()
    private val backendExecutor = Executors.newSingleThreadExecutor()
    private val backendChannelName = "com.example.docfinder/backend"
    @Volatile private var cancelRequested = false
    private var pendingFolderResult: MethodChannel.Result? = null
    private var pendingAllFilesAccessResult: MethodChannel.Result? = null
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "hasFolder" -> result.success(savedTreeUri() != null)
                "supportsAllFilesAccess" ->
                    result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.R)
                "hasAllFilesAccess" -> result.success(hasAllFilesAccess())
                "selectedFolderName" -> result.success(selectedFolderName())
                "pickFolder" -> pickFolder(result)
                "requestAllFilesAccess" -> requestAllFilesAccess(result)
                "accessibleStorageRoots" -> try {
                    result.success(accessibleStorageRoots())
                } catch (error: Exception) {
                    result.error("storage_roots", error.message, null)
                }
                "scanFolder" -> scanFolder(result)
                "cancelScan" -> {
                    cancelRequested = true
                    result.success(true)
                }
                "clearPrivateCopies" -> clearPrivateCopies(result)
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            backendChannelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "startLocalBackend" -> startLocalBackend(result)
                else -> result.notImplemented()
            }
        }
    }

    private fun startLocalBackend(result: MethodChannel.Result) {
        backendExecutor.execute {
            try {
                if (!Python.isStarted()) {
                    Python.start(AndroidPlatform(applicationContext))
                }
                val port = Python.getInstance()
                    .getModule("mobile.mobile_api")
                    .callAttr("start_server")
                    .toInt()
                runOnUiThread { result.success(port) }
            } catch (error: Exception) {
                runOnUiThread {
                    result.error(
                        "local_backend_start_failed",
                        error.message ?: "The local FastAPI service could not start.",
                        null
                    )
                }
            }
        }
    }

    private fun pickFolder(result: MethodChannel.Result) {
        if (pendingFolderResult != null) {
            result.error("selection_in_progress", "A folder selection is already open.", null)
            return
        }
        pendingFolderResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        intent.addFlags(
            Intent.FLAG_GRANT_READ_URI_PERMISSION or
                Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
        )
        @Suppress("DEPRECATION")
        startActivityForResult(intent, folderRequestCode)
    }

    @Deprecated("Handled for the Android folder picker result.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == allFilesAccessRequestCode) {
            val result = pendingAllFilesAccessResult
            pendingAllFilesAccessResult = null
            result?.success(hasAllFilesAccess())
            return
        }
        if (requestCode != folderRequestCode) return

        val result = pendingFolderResult
        pendingFolderResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result?.success(false)
            return
        }
        try {
            val flags = data.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION
            contentResolver.takePersistableUriPermission(uri, flags)
            getSharedPreferences("docfinder_storage", MODE_PRIVATE)
                .edit()
                .putString("tree_uri", uri.toString())
                .apply()
            result?.success(true)
        } catch (error: SecurityException) {
            result?.error("folder_access", error.message, null)
        }
    }

    private fun hasAllFilesAccess(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
            Environment.isExternalStorageManager()

    private fun requestAllFilesAccess(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            result.error(
                "unsupported_android_version",
                "Whole-storage scanning requires Android 11 or later.",
                null
            )
            return
        }
        if (hasAllFilesAccess()) {
            result.success(true)
            return
        }
        if (pendingAllFilesAccessResult != null) {
            result.error(
                "permission_request_in_progress",
                "An all-files access request is already open.",
                null
            )
            return
        }

        pendingAllFilesAccessResult = result
        val appSettingsIntent = Intent(
            Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
            Uri.parse("package:$packageName")
        )
        try {
            startActivityForResult(appSettingsIntent, allFilesAccessRequestCode)
        } catch (_: ActivityNotFoundException) {
            try {
                startActivityForResult(
                    Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION),
                    allFilesAccessRequestCode
                )
            } catch (error: ActivityNotFoundException) {
                pendingAllFilesAccessResult = null
                result.error(
                    "permission_settings_unavailable",
                    error.message ?: "Android storage settings are unavailable.",
                    null
                )
            }
        }
    }

    private fun accessibleStorageRoots(): List<String> {
        if (!hasAllFilesAccess()) {
            throw SecurityException("Grant all-files access before scanning storage.")
        }

        val volumeRoots = getSystemService(StorageManager::class.java)
            ?.storageVolumes
            ?.mapNotNull { it.directory }
            .orEmpty()
        @Suppress("DEPRECATION")
        val roots = (volumeRoots + Environment.getExternalStorageDirectory())
            .filter { it.exists() && it.isDirectory && it.canRead() }
            .map { it.canonicalPath }
            .distinct()
        if (roots.isEmpty()) {
            throw IllegalStateException("No readable shared-storage volumes were found.")
        }
        return roots
    }

    private fun scanFolder(result: MethodChannel.Result) {
        val uri = savedTreeUri()
        if (uri == null) {
            result.error("folder_not_selected", "Choose a folder before scanning.", null)
            return
        }
        cancelRequested = false
        val scanDirectory = File(
            File(filesDir, "indexed_documents"),
            UUID.randomUUID().toString()
        )
        scanExecutor.execute {
            try {
                if (!scanDirectory.mkdirs()) {
                    throw IllegalStateException("Could not create a private scan directory.")
                }
                val scanResult = copySupportedDocuments(Uri.parse(uri), scanDirectory)
                if (scanResult["cancelled"] == true) {
                    if (scanDirectory.exists() && !scanDirectory.deleteRecursively()) {
                        runOnUiThread {
                            result.error(
                                "scan_cleanup_failed",
                                "Cancelled scan copies could not be removed.",
                                null
                            )
                        }
                        return@execute
                    }
                }
                runOnUiThread { result.success(scanResult) }
            } catch (error: Exception) {
                scanDirectory.deleteRecursively()
                runOnUiThread {
                    result.error("folder_scan_failed", error.message, null)
                }
            }
        }
    }

    private fun savedTreeUri(): String? =
        getSharedPreferences("docfinder_storage", MODE_PRIVATE)
            .getString("tree_uri", null)

    private fun selectedFolderName(): String? {
        val treeUri = savedTreeUri()?.let(Uri::parse) ?: return null
        val documentUri = DocumentsContract.buildDocumentUriUsingTree(
            treeUri,
            DocumentsContract.getTreeDocumentId(treeUri)
        )
        val cursor = contentResolver.query(
            documentUri,
            arrayOf(OpenableColumns.DISPLAY_NAME),
            null,
            null,
            null
        ) ?: throw IllegalStateException("Could not read the selected folder name.")
        return cursor.use {
            if (cursor.moveToFirst()) {
                cursor.getString(
                    cursor.getColumnIndexOrThrow(OpenableColumns.DISPLAY_NAME)
                )
            } else {
                null
            }
        }
    }

    private fun clearPrivateCopies(result: MethodChannel.Result) {
        scanExecutor.execute {
            val directory = File(filesDir, "indexed_documents")
            val cleared = !directory.exists() || directory.deleteRecursively()
            runOnUiThread {
                if (cleared) {
                    result.success(true)
                } else {
                    result.error(
                        "private_cleanup_failed",
                        "Could not remove app-private document copies.",
                        null
                    )
                }
            }
        }
    }

    private fun copySupportedDocuments(
        treeUri: Uri,
        destination: File
    ): Map<String, Any> {
        if (!destination.exists() && !destination.mkdirs()) {
            throw IllegalStateException("Could not create private document storage.")
        }

        val supportedExtensions = setOf(
            "pdf", "doc", "docx", "docm", "dot", "dotx",
            "xls", "xlsx", "xlsm", "xlt", "xltx",
            "ppt", "pptx", "pptm", "pot", "potx",
            "txt", "text", "md", "markdown", "csv", "tsv",
            "rtf", "odt", "ods", "odp", "html", "htm", "xml",
            "json", "jsonl", "yaml", "yml", "ini", "conf",
            "properties", "eml", "sql", "log"
        )
        val pending = ArrayDeque<Pair<String, Int>>()
        pending.add(DocumentsContract.getTreeDocumentId(treeUri) to 0)
        val copied = mutableListOf<String>()
        val errors = mutableListOf<String>()
        var entriesVisited = 0
        var supportedFilesVisited = 0
        var totalBytesCopied = 0L
        var totalLimitReached = false

        while (pending.isNotEmpty() &&
            !cancelRequested &&
            entriesVisited < 10000 &&
            supportedFilesVisited < 500 &&
            !totalLimitReached
        ) {
            val (documentId, depth) = pending.removeFirst()
            val childrenUri =
                DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, documentId)
            val cursor = try {
                contentResolver.query(
                    childrenUri,
                    arrayOf(
                        DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                        DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                        DocumentsContract.Document.COLUMN_MIME_TYPE,
                        DocumentsContract.Document.COLUMN_SIZE,
                        DocumentsContract.Document.COLUMN_LAST_MODIFIED
                    ),
                    null,
                    null,
                    null
                )
            } catch (error: Exception) {
                errors.add(
                    "Could not read folder $documentId: " +
                        (error.message ?: "provider error")
                )
                continue
            }
            if (cursor == null) {
                errors.add("Could not read folder $documentId.")
                continue
            }
            cursor.use {
                val idColumn = cursor.getColumnIndexOrThrow(
                    DocumentsContract.Document.COLUMN_DOCUMENT_ID
                )
                val nameColumn = cursor.getColumnIndexOrThrow(
                    DocumentsContract.Document.COLUMN_DISPLAY_NAME
                )
                val mimeColumn = cursor.getColumnIndexOrThrow(
                    DocumentsContract.Document.COLUMN_MIME_TYPE
                )
                val sizeColumn = cursor.getColumnIndexOrThrow(
                    DocumentsContract.Document.COLUMN_SIZE
                )
                val modifiedColumn = cursor.getColumnIndexOrThrow(
                    DocumentsContract.Document.COLUMN_LAST_MODIFIED
                )

                while (cursor.moveToNext() &&
                    !cancelRequested &&
                    entriesVisited < 10000 &&
                    supportedFilesVisited < 500 &&
                    !totalLimitReached
                ) {
                    entriesVisited++
                    val childId = cursor.getString(idColumn)
                    val name = cursor.getString(nameColumn) ?: "document"
                    val mime = cursor.getString(mimeColumn)
                    if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                        if (depth < 20) pending.add(childId to depth + 1)
                        continue
                    }

                    val extension = name.substringAfterLast('.', "").lowercase()
                    if (extension !in supportedExtensions) continue
                    supportedFilesVisited++
                    val reportedSize =
                        if (cursor.isNull(sizeColumn)) -1L else cursor.getLong(sizeColumn)
                    if (reportedSize > 20L * 1024 * 1024) {
                        errors.add("$name: file size is outside the supported limit")
                        continue
                    }
                    if (reportedSize > 0L &&
                        totalBytesCopied + reportedSize > 512L * 1024 * 1024
                    ) {
                        totalLimitReached = true
                        break
                    }

                    val childUri =
                        DocumentsContract.buildDocumentUriUsingTree(treeUri, childId)
                    val safeName = name
                        .map {
                            if (it == '/' || it == '\\' || Character.isISOControl(it)) {
                                '_'
                            } else {
                                it
                            }
                        }
                        .joinToString("")
                        .take(120)
                        .ifBlank { "document.$extension" }
                    val target = File(
                        destination,
                        "${sha256(childUri.toString())}__$safeName"
                    )
                    val temporary = File(destination, "${target.name}.tmp")
                    try {
                        var copiedBytes = 0L
                        contentResolver.openInputStream(childUri)?.use { input ->
                            temporary.outputStream().buffered().use { output ->
                                val buffer = ByteArray(64 * 1024)
                                while (true) {
                                    val count = input.read(buffer)
                                    if (count < 0) break
                                    copiedBytes += count
                                    if (copiedBytes > 20L * 1024 * 1024 ||
                                        totalBytesCopied + copiedBytes > 512L * 1024 * 1024
                                    ) {
                                        throw IllegalArgumentException(
                                            "File or scan exceeded the supported size limit."
                                        )
                                    }
                                    output.write(buffer, 0, count)
                                }
                            }
                        } ?: throw IllegalStateException("Could not read the selected file.")

                        if (copiedBytes == 0L) {
                            throw IllegalArgumentException("The selected file is empty.")
                        }
                        if (!temporary.renameTo(target)) {
                            throw IllegalStateException("Could not save a private document copy.")
                        }
                        totalBytesCopied += copiedBytes
                        copied.add(target.absolutePath)
                    } catch (error: Exception) {
                        temporary.delete()
                        errors.add("$name: ${error.message ?: "copy failed"}")
                    }
                }
            }
        }

        if (entriesVisited >= 10000) errors.add("Folder scan stopped at the entry limit.")
        if (supportedFilesVisited >= 500) errors.add("Folder scan stopped at the file limit.")
        if (totalLimitReached) errors.add("Folder scan stopped at the total size limit.")
        return mapOf(
            "path" to destination.absolutePath,
            "copied" to copied.size,
            "errors" to errors,
            "cancelled" to cancelRequested
        )
    }

    private fun sha256(value: String): String {
        val bytes = MessageDigest.getInstance("SHA-256").digest(value.toByteArray())
        return bytes.joinToString("") { "%02x".format(it) }
    }

    override fun onDestroy() {
        scanExecutor.shutdown()
        if (Python.isStarted()) {
            backendExecutor.execute {
                try {
                    Python.getInstance().getModule("mobile.mobile_api")
                        .callAttr("stop_server")
                } catch (error: Exception) {
                    Log.w("DocFinder", "Could not stop the local FastAPI service.", error)
                }
            }
        }
        backendExecutor.shutdown()
        super.onDestroy()
    }
}
