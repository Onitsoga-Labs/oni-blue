// The Oni Blue mark, moving as in branding/BRAND.md → Motion.
// It stacks the boot splash's own pieces (build_files/render-plymouth.py), so the
// installer and the start-up screen (/usr/share/oni-blue/startup) move exactly
// like the boot screen. Every piece is a 400-unit canvas
// centred on the mark, so they stack without offsets.
//
// mode:
//   boot       Boot: the centre opens, the dots fly out, the ring draws in, the
//              dots light in turn, the comets fly out and spin up, then Drift
//   progress   Progress: the ring fills clockwise with `progress` (0..1), each dot
//              lights as its quarter completes, the comets Cycle
//   finish     Spin-up finish: ramp to 5x, brake, land "now" on top, dots thump
//              lit, centre pulses. Emits landed()
//   attention  Needs attention: brake to a stop, dots lit, centre beats twice
//   drift      Drift: a slow turn, the centre breathes
//   cycle      Cycle: the comets turn at cruise (1.4 s per turn), "working on it"
// built: true skips the build-in (the whole mark is there at once).
import QtQuick

Item {
    id: m
    property string mode: "boot"
    property real progress: 0
    property bool built: false
    signal landed()
    implicitWidth: 200
    implicitHeight: 200

    readonly property string dir: "file:///usr/share/plymouth/themes/oni-blue/"
    readonly property real cruise: 360 / 1.4      // Cycle: 1.4 s per turn
    readonly property real driftSpeed: 360 / 24   // Drift: 24 s per turn
    // Where each dot sits, from the centre (canvas units), clockwise from top right
    readonly property var dotAt: [[108.4, -108.4], [108.4, 108.4], [-108.4, 108.4], [-108.4, -108.4]]

    // ---- state, advanced every frame -------------------------------------------
    property real t: built ? 30 : 0     // time since the build-in started
    property real mt: 0                 // time in the current mode
    property real angle: 0              // comet rotation, degrees clockwise
    property real speed: 0              // degrees per second
    property real shown: 0              // the progress the ring shows (eases to `progress`)
    property var lit: [0, 0, 0, 0]
    property real thump: 0              // extra dot size at the finish
    property real beat: 0               // extra centre size
    property real landFrom: 0
    property real landDist: 0
    property bool hasLanded: false

    function clamp(x) { return x < 0 ? 0 : x > 1 ? 1 : x }
    function easeOut(x) { x = clamp(x); return 1 - Math.pow(1 - x, 3) }
    function easeIn(x) { x = clamp(x); return x * x * x }
    function sine(x) { x = clamp(x); return 0.5 - 0.5 * Math.cos(Math.PI * x) }
    function backOut(x) { x = clamp(x); const c = 1.70158; return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2) }
    function bump(x) { return x <= 0 || x >= 1 ? 0 : Math.sin(Math.PI * x) }
    function toward(v, target, maxStep) { return v + Math.max(-maxStep, Math.min(maxStep, target - v)) }

    onModeChanged: {
        mt = 0
        if (mode === "finish") { landDist = 0; hasLanded = false }
    }

    function step(dt) {
        dt = Math.min(dt, 0.05)
        t += dt
        mt += dt

        // Progress shown by the ring: eases toward the real number, never backwards
        const target = mode === "progress" ? clamp(progress) : 1
        shown = Math.max(shown, shown + (target - shown) * Math.min(1, dt * 3))
        if (target - shown < 0.002) shown = target

        // Dots: lit targets per mode, a quick fade (0.12 s) between them
        const nl = lit.slice()
        for (let i = 0; i < 4; i++) {
            let want = 0
            if (mode === "progress") want = shown >= (i + 1) / 4 - 0.001 ? 1 : 0
            else if (mode === "attention") want = 1
            else if (mode === "finish") want = mt > 0.9 && mt < 4.2 ? 1 : 0
            else {
                // Boot: they light in turn once the ring is drawn
                const on = 1.55 + 0.15 * i
                want = sine((t - on) / 0.12) - sine((t - on - 0.45) / 0.12)
            }
            nl[i] = toward(nl[i], want, dt / 0.12)
        }
        lit = nl

        // Comets
        if (mode === "finish") finishStep(dt)
        else {
            let want = cruise
            let rate = cruise * dt / 0.6                  // ease back to cruise in 0.6 s
            if (mode === "attention") { want = 0; rate = cruise * dt / 0.4 }   // brake in 0.4 s
            else if (mode === "boot" || mode === "drift") {
                // Drift: speed swells and eases by about a third, three times per turn
                want = driftSpeed * (1 + 0.33 * Math.sin(3 * angle * Math.PI / 180))
                if (mode === "boot" && t < 3.4) want = cruise   // the build-in spins up to cruise first
                if (mode === "boot" && t >= 3.4) rate = cruise * dt / 2.0
            }
            if (!built && t < 1.6) { speed = 0 }
            else if (!built && t < 2.4) speed = cruise * easeIn((t - 1.6) / 0.8)
            else speed = toward(speed, want, rate)
            angle = (angle + speed * dt) % 360
        }

        // Centre: breathes in Drift, beats twice in Needs attention, pulses at the finish
        if (mode === "attention") {
            const k = mt % 2.4
            beat = 0.08 * (bump((k - 0.45) / 0.25) + bump((k - 0.8) / 0.25))
        } else if (mode === "drift" || (mode === "boot" && t > 3.4))
            beat = 0.02 * Math.sin(2 * Math.PI * mt / 4)
        else if (mode !== "finish") beat = toward(beat, 0, dt)
    }

    function finishStep(dt) {
        const ft = mt
        if (ft < 0.7) speed = cruise + 4 * cruise * easeIn(ft / 0.7)
        else if (ft < 0.9) speed = 5 * cruise
        if (ft < 0.9) { angle += speed * dt; return }
        if (landDist === 0) {
            // Land on a multiple of 120° (one comet), so "now" ends on top
            landFrom = angle
            const coast = speed * 1.5 / 3
            landDist = Math.ceil((angle + coast) / 120) * 120 - angle
            if (landDist < coast * 0.6) landDist += 120
        }
        angle = landFrom + landDist * easeOut((ft - 0.9) / 1.5)
        speed = 0
        thump = 0.3 * bump((ft - 2.2) / 0.45)
        beat = 0.1 * bump((ft - 2.25) / 0.5)
        if (ft > 3.1 && !hasLanded) { hasLanded = true; angle = angle % 360; landed() }
    }

    FrameAnimation { running: m.visible; onTriggered: m.step(frameTime) }

    // ---- pieces -------------------------------------------------------------------
    readonly property real s: Math.min(width, height)
    readonly property real centerP: built ? 1 : easeOut(t / 0.4)
    readonly property real ringBuild: built ? 1 : easeOut((t - 0.85) / 0.6)
    readonly property real ringP: Math.min(ringBuild, shown)
    readonly property int ringFrame: Math.min(23, Math.floor(ringP * 24))
    readonly property real cometScale: built ? 1 : (t < 1.6 ? 0 : 0.35 + 0.65 * easeOut((t - 1.6) / 0.55))

    Repeater {
        model: 24
        Image {
            required property int index
            anchors.centerIn: parent
            width: m.s; height: m.s
            source: m.dir + "ring-" + String(index).padStart(2, "0") + ".png"
            visible: m.ringP > 0 && index === m.ringFrame
            smooth: true; mipmap: true
        }
    }

    Repeater {
        model: 4
        Item {
            id: dot
            required property int index
            anchors.centerIn: parent
            width: m.s; height: m.s
            readonly property real p: m.built ? 1 : m.backOut((m.t - 0.3 - 0.08 * index) / 0.55)
            readonly property real ox: m.dotAt[index][0] * m.s / 400
            readonly property real oy: m.dotAt[index][1] * m.s / 400
            visible: p > 0
            transform: [
                Scale { origin.x: m.s / 2 + dot.ox; origin.y: m.s / 2 + dot.oy; xScale: 1 + m.thump; yScale: 1 + m.thump },
                Translate { x: -(1 - dot.p) * dot.ox; y: -(1 - dot.p) * dot.oy }
            ]
            Image { anchors.fill: parent; source: m.dir + "tick-" + dot.index + "-off.png"; smooth: true; mipmap: true }
            Image { anchors.fill: parent; source: m.dir + "tick-" + dot.index + "-on.png"; smooth: true; mipmap: true; opacity: m.lit[dot.index] }
        }
    }

    Image {
        anchors.centerIn: parent
        width: m.s; height: m.s
        source: m.dir + "comets.png"
        smooth: true; mipmap: true
        visible: m.cometScale > 0.01
        rotation: m.angle
        scale: m.cometScale
    }

    Image {
        anchors.centerIn: parent
        width: m.s; height: m.s
        source: m.dir + "center.png"
        smooth: true; mipmap: true
        visible: m.centerP > 0.01
        scale: m.centerP * (1 + m.beat)
    }
}
