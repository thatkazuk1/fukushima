/**
 * Build Hyprland commands with legacy or Lua syntax.
 * These pure functions return command text or process arguments.
 * QML can import this file. Node can load it for tests.
 */

function luaString(s) {
    return '"' + String(s)
        .replace(/\0/g, "")
        .replace(/\\/g, "\\\\")
        .replace(/"/g, '\\"')
        .replace(/\n/g, "\\n")
        .replace(/\r/g, "\\r") + '"';
}

function windowAddress(addr) {
    var address = String(addr);
    return address.indexOf("0x") === 0 ? address : "0x" + address;
}

function focusWorkspace(lua, workspace) {
    if (lua)
        return "hl.dsp.focus({ workspace = " + luaString(workspace) + " })";
    return "workspace " + workspace;
}

function focusMonitor(lua, name) {
    if (lua)
        return "hl.dsp.focus({ monitor = " + luaString(name) + " })";
    return "focusmonitor " + name;
}

function focusWindow(lua, addr) {
    var window = "address:" + windowAddress(addr);
    if (lua)
        return "hl.dsp.focus({ window = " + luaString(window) + " })";
    return "focuswindow " + window;
}

function moveToWorkspace(lua, addr, workspace, follow) {
    var window = "address:" + windowAddress(addr);
    if (lua)
        return "hl.dsp.window.move({ workspace = " + luaString(workspace)
            + ", follow = " + (follow ? "true" : "false")
            + ", window = " + luaString(window) + " })";
    return (follow ? "movetoworkspace " : "movetoworkspacesilent ")
        + workspace + "," + window;
}

function exit(lua) {
    return lua ? "hl.dsp.exit()" : "exit";
}

function monitorScale(lua, name, scale) {
    if (lua)
        return ["hyprctl", "eval", "hl.monitor({ output = " + luaString(name)
            + ", mode = " + luaString("preferred")
            + ", position = " + luaString("auto")
            + ", scale = " + luaString(scale) + " })"];
    return ["hyprctl", "keyword", "monitor", name + ",preferred,auto," + scale];
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        luaString: luaString,
        windowAddress: windowAddress,
        focusWorkspace: focusWorkspace,
        focusMonitor: focusMonitor,
        focusWindow: focusWindow,
        moveToWorkspace: moveToWorkspace,
        exit: exit,
        monitorScale: monitorScale
    };
}
