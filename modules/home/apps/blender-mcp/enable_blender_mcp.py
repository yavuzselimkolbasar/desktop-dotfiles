# Turns on the "MCP for Blender" add-on (installed by the NixOS config, next to
# this file in addons/) every time Blender starts, so AI agents can connect
# without a trip to Preferences. Its server listens on localhost:9876 only.
#
# It runs from a timer because startup scripts register before the user's
# preferences load, and loading them resets the list of enabled add-ons.
import addon_utils
import bpy


def _enable():
    if "blender_mcp" not in bpy.context.preferences.addons:
        addon_utils.enable("blender_mcp", default_set=True, persistent=True)
    return None  # run once


def register():
    bpy.app.timers.register(_enable, first_interval=0.1, persistent=True)


def unregister():
    pass
