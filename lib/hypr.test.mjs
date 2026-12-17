/**
 * Check Hyprland command text and process arguments.
 * Check that Lua strings keep special characters inside quotes.
 */
import { createRequire } from "node:module";
const require = createRequire(import.meta.url);
const H = require("./hypr.js");

let failed = 0;
function eq(actual, expected, msg) {
    const a = JSON.stringify(actual);
    const e = JSON.stringify(expected);
    if (a === e) console.log("PASS " + msg);
    else { failed++; console.log("FAIL " + msg + "\n  expected " + e + "\n  got      " + a); }
}
function ok(cond, msg) { eq(!!cond, true, msg); }

eq(H.luaString(""), '""', "Add quotes to an empty string");
eq(H.luaString(3), '"3"', "Convert a number to a Lua string");
eq(H.luaString(null), '"null"', "Convert null to a Lua string");
eq(H.luaString('a"b\\c\nd\re\0f\0'), '"a\\"b\\\\c\\nd\\ref"',
    "Escape special characters and remove all NUL characters");

eq(H.windowAddress("abc"), "0xabc", "Add the address prefix");
eq(H.windowAddress("0xabc"), "0xabc", "Keep the address prefix");
eq(H.windowAddress(123), "0x123", "Convert an address to a string");
eq(H.windowAddress("abc0x"), "0xabc0x", "Check the prefix at the start");

for (const workspace of [3, "3"]) {
    eq(H.focusWorkspace(false, workspace), "workspace 3",
        "Build a legacy workspace command from a " + typeof workspace);
    eq(H.focusWorkspace(true, workspace), 'hl.dsp.focus({ workspace = "3" })',
        "Build a Lua workspace command from a " + typeof workspace);
}

eq(H.focusMonitor(false, "eDP-1"), "focusmonitor eDP-1", "Build a legacy monitor command");
eq(H.focusMonitor(true, "eDP-1"), 'hl.dsp.focus({ monitor = "eDP-1" })',
    "Build a Lua monitor command");

for (const addr of ["abc", "0xabc"]) {
    eq(H.focusWindow(false, addr), "focuswindow address:0xabc", "Build a legacy window command");
    eq(H.focusWindow(true, addr), 'hl.dsp.focus({ window = "address:0xabc" })',
        "Build a Lua window command");
    for (const workspace of [3, "3", "special:minimized"]) {
        for (const follow of [true, false]) {
            eq(H.moveToWorkspace(false, addr, workspace, follow),
                (follow ? "movetoworkspace " : "movetoworkspacesilent ") + workspace + ",address:0xabc",
                "Build a legacy move command with follow set to " + follow);
            eq(H.moveToWorkspace(true, addr, workspace, follow),
                'hl.dsp.window.move({ workspace = "' + workspace + '", follow = ' + follow
                    + ', window = "address:0xabc" })',
                "Build a Lua move command with follow set to " + follow);
        }
    }
}

eq(H.exit(false), "exit", "Build a legacy exit command");
eq(H.exit(true), "hl.dsp.exit()", "Build a Lua exit command");

for (const scale of [1.25, "1.25"]) {
    eq(H.monitorScale(false, "eDP-1", scale),
        ["hyprctl", "keyword", "monitor", "eDP-1,preferred,auto,1.25"],
        "Build legacy monitor scale arguments");
    eq(H.monitorScale(true, "eDP-1", scale),
        ["hyprctl", "eval", 'hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = "1.25" })'],
        "Build Lua monitor scale arguments");
}

// Keep text that looks like a command inside each Lua string.
const input = '\"); hl.dsp.exit(); --\\\n\r\0';
const escaped = '\\\"); hl.dsp.exit(); --\\\\\\n\\r';
eq(H.luaString(input), '"' + escaped + '"', "Keep command text inside a Lua string");
const commands = [
    [H.focusWorkspace(true, input), 'hl.dsp.focus({ workspace = "' + escaped + '" })'],
    [H.focusMonitor(true, input), 'hl.dsp.focus({ monitor = "' + escaped + '" })'],
    [H.focusWindow(true, input), 'hl.dsp.focus({ window = "address:0x' + escaped + '" })'],
    [H.moveToWorkspace(true, input, input, false),
        'hl.dsp.window.move({ workspace = "' + escaped + '", follow = false, window = "address:0x' + escaped + '" })'],
    [H.monitorScale(true, input, input)[2],
        'hl.monitor({ output = "' + escaped + '", mode = "preferred", position = "auto", scale = "' + escaped + '" })']
];
for (const [actual, expected] of commands) {
    eq(actual, expected, "Keep special characters inside command strings");
    ok(!/[\n\r\0]/.test(actual), "Remove literal line breaks and NUL characters");
}

process.exit(failed === 0 ? 0 : 1);
