package com.example.silent_caller

import android.Manifest
import android.app.role.RoleManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build

/** Shared role and permission checks used by the UI bridge and the receiver. */
object Roles {

    fun screeningSupported(): Boolean = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q

    fun screeningRoleAvailable(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val rm = context.getSystemService(RoleManager::class.java) ?: return false
        return rm.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)
    }

    fun hasScreeningRole(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val rm = context.getSystemService(RoleManager::class.java) ?: return false
        return rm.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)
    }

    /** True when the primary, gapless path is fully wired up. */
    fun screeningActive(context: Context): Boolean =
        screeningSupported() && hasScreeningRole(context)

    fun hasPhonePermissions(context: Context): Boolean =
        granted(context, Manifest.permission.READ_PHONE_STATE) &&
            granted(context, Manifest.permission.READ_CALL_LOG)

    fun hasContactsPermission(context: Context): Boolean =
        granted(context, Manifest.permission.READ_CONTACTS)

    fun hasNotificationPermission(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            granted(context, Manifest.permission.POST_NOTIFICATIONS)

    fun hasSmsPermission(context: Context): Boolean =
        granted(context, Manifest.permission.SEND_SMS)

    fun granted(context: Context, permission: String): Boolean =
        context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED
}
