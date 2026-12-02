pragma ComponentBehavior: Bound

import QtQuick
import "../config"

/**
 * Liquid move of the active workspace marker between two dots. The marker pulls
 * a thin neck toward the target, its mass flows through the neck, it lands with
 * a splash of droplets, and it settles back into the long marker. The host draws
 * the resting dots and hides its own marker while `running`.
 *
 * One value `t` goes from 0 to 1 and every shape is a function of it. The canvas
 * paints only during a move, so it costs nothing at rest. It is taller than the
 * host row, so that the droplets have room.
 */
Item {
    id: root

    property real s: 1
    property real dotW: 5 * s
    property real stickW: 17 * s
    property color color: Theme.vermLit

    property real fromX: 0
    property real toX: 0
    property real t: 1

    readonly property bool running: anim.running

    function run(from, to) {
        anim.stop();
        root.fromX = from;
        root.toX = to;
        root.t = 0;
        anim.start();
    }

    function stop() {
        anim.stop();
    }

    height: 34 * s

    NumberAnimation {
        id: anim
        target: root
        property: "t"
        from: 0
        to: 1
        duration: Math.round(520 * Motion.mult)
    }

    onTChanged: canvas.requestPaint()
    onRunningChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        // A margin on each side, so a droplet at an end dot is not cut off.
        readonly property real pad: 12 * root.s
        x: -pad
        width: root.width + 2 * pad
        height: root.height
        visible: anim.running

        function clamp(v) { return Math.max(0, Math.min(1, v)); }
        function easeOut(v) { return 1 - Math.pow(1 - v, 3); }
        function easeInOut(v) { return v < 0.5 ? 4 * v * v * v : 1 - Math.pow(-2 * v + 2, 3) / 2; }
        function mix(a, b, k) { return a + (b - a) * k; }

        function dot(ctx, x, y, r) {
            if (r <= 0)
                return;
            ctx.beginPath();
            ctx.arc(x, y, r, 0, 2 * Math.PI);
            ctx.fill();
        }

        /** A horizontal capsule with half length `hl` and half height `hh`. */
        function capsule(ctx, x, y, hl, hh) {
            const half = Math.max(hl, hh);
            ctx.beginPath();
            ctx.arc(x - half + hh, y, hh, Math.PI / 2, 3 * Math.PI / 2);
            ctx.arc(x + half - hh, y, hh, -Math.PI / 2, Math.PI / 2);
            ctx.closePath();
            ctx.fill();
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            if (!anim.running)
                return;

            const t = root.t;
            const y = height / 2;
            const r = root.dotW / 2;
            const rest = root.stickW / 2;
            const x0 = root.fromX + pad;
            const x1 = root.toX + pad;
            const dir = x1 >= x0 ? 1 : -1;
            ctx.fillStyle = root.color;
            ctx.strokeStyle = root.color;
            ctx.lineCap = "round";

            if (t < 0.55) {
                // Flight: neck first, then the mass, then the tail catches up.
                const lead = mix(x0, x1, easeOut(clamp(t / 0.3)));
                const mass = mix(x0, x1, easeInOut(clamp((t - 0.08) / 0.47)));
                const tail = mix(x0, mass, clamp((t - 0.25) / 0.3));
                const swell = Math.sin(Math.PI * clamp(t / 0.55));
                const neck = r * 1.1 * (1 - 0.6 * clamp((t - 0.3) / 0.25));

                ctx.lineWidth = neck;
                ctx.beginPath();
                ctx.moveTo(tail, y);
                ctx.lineTo(lead, y);
                ctx.stroke();

                dot(ctx, lead, y, r * 0.9);
                dot(ctx, tail, y, r * (1 - clamp((t - 0.2) / 0.35)));
                capsule(ctx, mass, y, mix(rest, r * 1.8, swell), r * (1 + 0.45 * swell));
                return;
            }

            // Landing: the blob bulges and settles, and droplets fly out.
            const u = clamp((t - 0.55) / 0.45);
            const bulge = Math.sin(Math.PI * clamp(u * 1.35)) * (1 - u * 0.4);
            capsule(ctx, x1, y, mix(r * 1.8, rest, easeOut(u)), r * (1 + 0.8 * bulge));

            // angle in degrees, reach, size. The angles lean away from the travel.
            const drops = [[-95, 1.0, 0.42], [-140, 0.8, 0.3], [75, 0.9, 0.34],
                           [118, 1.15, 0.52], [158, 0.85, 0.38]];
            ctx.globalAlpha = 1 - u * u;
            for (let i = 0; i < drops.length; i++) {
                const a = drops[i][0] * Math.PI / 180;
                const d = r * (1.4 + 2.8 * drops[i][1] * easeOut(u));
                dot(ctx, x1 + dir * Math.cos(a) * (d + rest * 0.35), y + Math.sin(a) * d,
                    r * 1.6 * drops[i][2] * (1 - u * 0.5));
            }
            ctx.globalAlpha = 1;
        }
    }
}
