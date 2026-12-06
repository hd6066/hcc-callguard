package `in`.hariom.callguard.permissions

import android.Manifest
import android.app.role.RoleManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.content.ContextCompat
import dagger.hilt.android.qualifiers.ApplicationContext
import `in`.hariom.callguard.domain.model.ScreeningRoleStatus
import javax.inject.Inject
import javax.inject.Singleton

/** Reads the real Android permission and role state. Nothing here is cached. */
@Singleton
class PermissionChecker @Inject constructor(
    @ApplicationContext private val context: Context
) {

    fun isContactsGranted(): Boolean =
        ContextCompat.checkSelfPermission(context, Manifest.permission.READ_CONTACTS) ==
            PackageManager.PERMISSION_GRANTED

    fun screeningRoleStatus(): ScreeningRoleStatus {
        val roleManager = context.getSystemService(RoleManager::class.java)
            ?: return ScreeningRoleStatus.UNAVAILABLE
        if (!roleManager.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)) {
            return ScreeningRoleStatus.UNAVAILABLE
        }
        return if (roleManager.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)) {
            ScreeningRoleStatus.HELD
        } else {
            ScreeningRoleStatus.NOT_HELD
        }
    }

    /** Null when the device does not offer the role. */
    fun createRoleRequestIntent(): Intent? {
        val roleManager = context.getSystemService(RoleManager::class.java) ?: return null
        if (!roleManager.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)) return null
        return roleManager.createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING)
    }
}
