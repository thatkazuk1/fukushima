import { createRequire } from "node:module";
const require = createRequire(import.meta.url);
const U = require("./usage.js");

let failed = 0;
function eq(actual, expected, msg) {
    const a = JSON.stringify(actual);
    const e = JSON.stringify(expected);
    if (a === e) console.log("PASS " + msg);
    else { failed++; console.log("FAIL " + msg + "\n  expected " + e + "\n  got      " + a); }
}

const reset = 1797317999;
const key = "provider:session";
function rows(pct, resetsAt = reset, status = "ok") {
    return [{ id: "provider", status, windows: [{ key: "session", pct, resetsAt }] }];
}
function latch(level, resetsAt = reset) {
    return { [key]: { level, resetsAt } };
}
function levels(result) {
    return result.alerts.map(alert => alert.level);
}

// Check the first read at each warning level.
for (const pct of [0, 79, 80, 94, 95, 99, 100]) {
    const expected = pct >= 100 ? 100 : pct >= 95 ? 95 : pct >= 80 ? 80 : 0;
    const result = U.checkAlerts(rows(pct), {}, false);
    eq(result.latches, latch(expected), "The first read sets the latch at " + pct + " percent.");
    eq(levels(result), [], "The first read sends no warning at " + pct + " percent.");
    eq(levels(U.checkAlerts(rows(pct), result.latches, true)), [],
        "The next read sends no repeat warning at " + pct + " percent.");
}

// Check each level and changes below a level.
let state = U.checkAlerts(rows(79), {}, false).latches;
for (const [pct, expected, highest] of [
    [80, [80], 80], [80, [], 80], [95, [95], 95],
    [94, [], 95], [95, [], 95], [80, [], 95],
    [100, [100], 100], [99, [], 100], [100, [], 100],
    [79, [], 0], [80, [80], 80], [95, [95], 95], [100, [100], 100]
]) {
    const result = U.checkAlerts(rows(pct), state, true);
    eq(levels(result), expected, "Check warnings at " + pct + " percent after level " + state[key].level + ".");
    eq(result.latches[key].level, highest, "Keep the required level at " + pct + " percent.");
    state = result.latches;
}
eq(levels(U.checkAlerts(rows(100), latch(0), true)), [100],
    "A direct increase to 100 percent sends only the highest warning.");

// Check reset time changes in both directions, including the one hour limit.
for (const delta of [0, 1, -1, 3599, -3599, 3600, -3600]) {
    const result = U.checkAlerts(rows(95, reset + delta), latch(95), true);
    eq(levels(result), [], "A reset time change of " + delta + " seconds sends no repeat warning.");
    eq(result.latches, latch(95), "Keep the latch after a reset time change of " + delta + " seconds.");
}
eq(levels(U.checkAlerts(rows(95, 1797318000), latch(95, 1797317999), true)), [],
    "Reset times 1797317999 and 1797318000 belong to the same window.");
for (const delta of [3601, -3601, 18000]) {
    const result = U.checkAlerts(rows(80, reset + delta), latch(100), true);
    eq(levels(result), [80], "A reset time change of " + delta + " seconds permits a new warning.");
    eq(result.latches, latch(80, reset + delta), "A new window stores its level and reset time.");
    eq(levels(U.checkAlerts(rows(80, reset + delta), result.latches, true)), [],
        "The new window sends each warning only once.");
}
let result = U.checkAlerts(rows(95, reset + 3600), latch(95), true);
result = U.checkAlerts(rows(95, reset + 3601), result.latches, true);
eq(levels(result), [95], "Compare each reset time with the latched time.");

// Check reads with no known reset time.
result = U.checkAlerts(rows(95, 0), latch(95), true);
eq(levels(result), [], "An unknown reset time does not start a new window.");
eq(result.latches, latch(95), "An unknown reset time does not erase the known time.");
result = U.checkAlerts(rows(95), result.latches, true);
eq(levels(result), [], "The known time can return without a repeat warning.");
result = U.checkAlerts(rows(100, 0), latch(95), true);
eq(levels(result), [100], "An unknown reset time permits a higher warning level.");
eq(result.latches, latch(100), "A higher warning level keeps the known reset time.");
result = U.checkAlerts(rows(79, 0), latch(100), true);
eq(result.latches, latch(0), "Use below 80 percent clears the level and keeps the known time.");
for (const resetsAt of [0, reset]) {
    result = U.checkAlerts(rows(95, resetsAt), latch(95, 0), true);
    eq(levels(result), [], "A latched time of zero does not start a new window.");
    eq(result.latches, latch(95, resetsAt), "Store the first known reset time.");
}
result = U.checkAlerts(rows(95, 0), {}, false);
eq(result.latches, latch(95, 0), "The first read can set a latch with no known reset time.");
eq(levels(result), [], "The first read sends no warning with an unknown reset time.");

// Keep latches when data is not available.
for (const status of ["stale", "unavailable", "error"]) {
    result = U.checkAlerts(rows(100, reset + 18000, status), latch(95), true);
    eq(levels(result), [], "A provider with status " + status + " sends no warning.");
    eq(result.latches, latch(95), "A provider with status " + status + " keeps its latch.");
    eq(U.checkAlerts(rows(79, 0, status), latch(95), true).latches, latch(95),
        "A provider with status " + status + " cannot clear its latch.");
    eq(U.checkAlerts(rows(100, reset, status), {}, false).latches, {},
        "The first read skips a provider with status " + status + ".");
}
for (const missing of [[], [{ id: "provider", status: "ok", windows: [] }]]) {
    result = U.checkAlerts(missing, latch(95), true);
    eq(result.latches, latch(95), "Missing data keeps the latch.");
    eq(levels(result), [], "Missing data sends no warning.");
    eq(levels(U.checkAlerts(rows(95), result.latches, true)), [],
        "Data can return without a repeat warning.");
}
eq(levels(U.checkAlerts(rows(80), {}, true)), [80],
    "A window first seen after the first read can send a warning.");

// Keep each provider and window separate. Check that input data does not change.
const input = rows(95);
input[0].windows.push({ key: "weekly", pct: 80, resetsAt: reset });
input.push({ id: "second", status: "ok", windows: [{ key: "session", pct: 100, resetsAt: reset }] });
const previous = latch(95);
function freeze(value) {
    if (value && typeof value === "object") {
        Object.values(value).forEach(freeze);
        Object.freeze(value);
    }
}
freeze(input);
freeze(previous);
result = U.checkAlerts(input, previous, true);
eq(result.alerts.map(alert => [alert.provider.id, alert.window.key, alert.level]),
    [["provider", "weekly", 80], ["second", "session", 100]],
    "Each provider and window has its own warning level.");
eq(result.latches, {
    ...latch(95),
    "provider:weekly": { level: 80, resetsAt: reset },
    "second:session": { level: 100, resetsAt: reset }
}, "Store a separate latch for each provider and window.");
eq(previous, latch(95), "Do not change the input latches.");

process.exit(failed === 0 ? 0 : 1);
