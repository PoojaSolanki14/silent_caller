package com.example.silent_caller

import android.Manifest
import android.app.Activity
import android.app.role.RoleManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var pendingRoleResult: MethodChannel.Result? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingImportResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStatus" -> result.success(status())

                    // Wallpaper-derived accent for Material You theming.
                    // Null below Android 12; Dart falls back to its own seed.
                    "getSystemAccent" -> result.success(
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            getColor(android.R.color.system_accent1_500)
                        } else {
                            null
                        }
                    )

                    "getRules" -> result.success(Store.rulesJson(this))

                    "saveRules" -> {
                        Store.saveRulesJson(this, call.arguments as String)
                        result.success(true)
                    }

                    "getSettings" -> result.success(Store.settingsJson(this))

                    "saveSettings" -> {
                        Store.saveSettingsJson(this, call.arguments as String)
                        result.success(true)
                    }

                    "getLog" -> result.success(Store.logJson(this))

                    "clearLog" -> {
                        Store.clearLog(this)
                        result.success(true)
                    }

                    "requestScreeningRole" -> requestScreeningRole(result)

                    "requestPhonePermissions" -> requestPermissions(
                        result,
                        arrayOf(
                            Manifest.permission.READ_PHONE_STATE,
                            Manifest.permission.READ_CALL_LOG,
                        ),
                    ) { Roles.hasPhonePermissions(this) }

                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                            result.success(true)
                        } else {
                            requestPermissions(
                                result,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            ) { Roles.hasNotificationPermission(this) }
                        }
                    }

                    "requestSmsPermission" -> requestPermissions(
                        result,
                        arrayOf(Manifest.permission.SEND_SMS),
                    ) { Roles.hasSmsPermission(this) }

                    "openDndSettings" -> {
                        startActivity(
                            Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                        )
                        result.success(true)
                    }

                    "openAppSettings" -> {
                        startActivity(
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName"),
                            )
                        )
                        result.success(true)
                    }

                    "exportBackup" -> startExport(result)

                    "importBackup" -> startImport(result)

                    else -> result.notImplemented()
                }
            }
    }

    private fun status(): Map<String, Any> = mapOf(
        "sdkInt" to Build.VERSION.SDK_INT,
        "screeningSupported" to Roles.screeningSupported(),
        "screeningRoleAvailable" to Roles.screeningRoleAvailable(this),
        "hasScreeningRole" to Roles.hasScreeningRole(this),
        "hasPhonePermissions" to Roles.hasPhonePermissions(this),
        "hasContactsPermission" to Roles.hasContactsPermission(this),
        "hasNotificationPermission" to Roles.hasNotificationPermission(this),
        "hasSmsPermission" to Roles.hasSmsPermission(this),
        "hasDndAccess" to RingerGuard.hasDndAccess(this),
    )

    // ---- role and permission requests ----------------------------------

    private fun requestScreeningRole(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.success(false)
            return
        }
        val rm = getSystemService(RoleManager::class.java)
        if (rm == null || !rm.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)) {
            result.success(false)
            return
        }
        if (rm.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)) {
            result.success(true)
            return
        }
        pendingRoleResult = result
        startActivityForResult(
            rm.createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING),
            REQUEST_ROLE,
        )
    }

    private var permissionCheck: (() -> Boolean)? = null

    private fun requestPermissions(
        result: MethodChannel.Result,
        permissions: Array<String>,
        check: () -> Boolean,
    ) {
        if (check()) {
            result.success(true)
            return
        }
        pendingPermissionResult = result
        permissionCheck = check
        requestPermissions(permissions, REQUEST_PERMISSIONS)
    }

    // ---- backup via the system file picker -----------------------------

    private fun startExport(result: MethodChannel.Result) {
        pendingExportResult = result
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/json"
            putExtra(Intent.EXTRA_TITLE, "silent-caller-backup.json")
        }
        startActivityForResult(intent, REQUEST_EXPORT)
    }

    private fun startImport(result: MethodChannel.Result) {
        pendingImportResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        startActivityForResult(intent, REQUEST_IMPORT)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQUEST_ROLE -> {
                pendingRoleResult?.success(resultCode == Activity.RESULT_OK)
                pendingRoleResult = null
            }

            REQUEST_EXPORT -> {
                val uri = data?.data
                val ok = if (resultCode == Activity.RESULT_OK && uri != null) {
                    writeBackup(uri)
                } else {
                    false
                }
                pendingExportResult?.success(ok)
                pendingExportResult = null
            }

            REQUEST_IMPORT -> {
                val uri = data?.data
                val restored = if (resultCode == Activity.RESULT_OK && uri != null) {
                    readBackup(uri)
                } else {
                    // -2 means the user backed out, which is not an error.
                    -2
                }
                pendingImportResult?.success(restored)
                pendingImportResult = null
            }
        }
    }

    private fun writeBackup(uri: Uri): Boolean = try {
        contentResolver.openOutputStream(uri)?.use { stream ->
            stream.write(Store.exportJson(this).toByteArray())
        }
        true
    } catch (e: Exception) {
        Log.e(TAG, "Export failed", e)
        false
    }

    private fun readBackup(uri: Uri): Int = try {
        val raw = contentResolver.openInputStream(uri)?.use {
            it.readBytes().toString(Charsets.UTF_8)
        }
        if (raw == null) -1 else Store.importJson(this, raw)
    } catch (e: Exception) {
        Log.e(TAG, "Import failed", e)
        -1
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_PERMISSIONS) {
            pendingPermissionResult?.success(permissionCheck?.invoke() ?: false)
            pendingPermissionResult = null
            permissionCheck = null
        }
    }

    private companion object {
        const val TAG = "SilentCaller"
        const val CHANNEL = "com.example.silent_caller/native"
        const val REQUEST_ROLE = 4201
        const val REQUEST_PERMISSIONS = 4202
        const val REQUEST_EXPORT = 4203
        const val REQUEST_IMPORT = 4204
    }
}
