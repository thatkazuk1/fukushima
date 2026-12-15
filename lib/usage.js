/** Pure functions for usage warning latches. No QML or I/O. */
function levelFor(pct, levels) {
    var limits = levels || [80, 95, 100];
    var level = 0;
    for (var i = 0; i < limits.length; i++) {
        if (pct >= limits[i])
            level = limits[i];
    }
    return level;
}

/** Return the next latches and warnings. Do not change the input data. */
function checkAlerts(rows, latches, baselined, levels) {
    var next = {};
    var alerts = [];
    // Keep latches for missing windows and providers that are not ok.
    Object.keys(latches).forEach(function(key) { next[key] = latches[key]; });
    for (var i = 0; i < rows.length; i++) {
        var p = rows[i];
        if (p.status !== "ok")
            continue;
        for (var j = 0; j < p.windows.length; j++) {
            var w = p.windows[j];
            var key = p.id + ":" + w.key;
            var level = levelFor(w.pct, levels);
            var prev = latches[key];
            var newWindow = prev && prev.resetsAt > 0 && w.resetsAt > 0
                && Math.abs(prev.resetsAt - w.resetsAt) > 3600;
            var prevLevel = prev && !newWindow ? prev.level : 0;
            if (baselined && level > prevLevel)
                alerts.push({ provider: p, window: w, level: level });
            next[key] = {
                level: level === 0 ? 0 : Math.max(prevLevel, level),
                // Keep the known reset time until a new window starts.
                resetsAt: prev && prev.resetsAt > 0 && !newWindow ? prev.resetsAt : w.resetsAt
            };
        }
    }
    return { latches: next, alerts: alerts };
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = { levelFor: levelFor, checkAlerts: checkAlerts };
}
