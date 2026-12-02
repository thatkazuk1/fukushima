pragma Singleton
import Quickshell
import Quickshell.Hyprland
import "../lib/hypr.js" as HyprLib

/**
 * Send Hyprland commands with the active configuration syntax.
 */
Singleton {
    id: root

    readonly property bool lua: Hyprland.usingLua

    function focusWorkspace(workspace) {
        Hyprland.dispatch(HyprLib.focusWorkspace(root.lua, workspace));
    }

    function focusMonitor(name) {
        Hyprland.dispatch(HyprLib.focusMonitor(root.lua, name));
    }

    function focusWindow(addr) {
        Hyprland.dispatch(HyprLib.focusWindow(root.lua, addr));
    }

    function moveToWorkspace(addr, workspace, follow) {
        Hyprland.dispatch(HyprLib.moveToWorkspace(root.lua, addr, workspace, follow));
    }

    function exit() {
        Hyprland.dispatch(HyprLib.exit(root.lua));
    }

    function setMonitorScale(name, scale) {
        Quickshell.execDetached(HyprLib.monitorScale(root.lua, name, scale));
    }
}
