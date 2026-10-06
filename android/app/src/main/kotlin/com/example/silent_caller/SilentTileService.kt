package com.example.silent_caller

import android.graphics.drawable.Icon
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/** Flips the master switch straight from the notification shade. */
class SilentTileService : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        render()
    }

    override fun onClick() {
        super.onClick()
        Store.setEnabled(this, !Store.isEnabled(this))
        render()
    }

    private fun render() {
        val tile = qsTile ?: return
        val enabled = Store.isEnabled(this)
        val count = Store.rules(this).size

        tile.state = if (enabled) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.label = "Silent Caller"
        tile.icon = Icon.createWithResource(this, R.drawable.ic_status_silenced)
        tile.contentDescription = if (enabled) {
            "Silencing $count contacts"
        } else {
            "Silencing is off"
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = if (enabled) "$count silenced" else "Off"
        }
        tile.updateTile()
    }
}
