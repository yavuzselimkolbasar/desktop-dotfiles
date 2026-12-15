// Opens chosen apps at a fixed place on a fixed monitor. GNOME has no window
// rules of its own. Two kinds of rules, both a monitor connector ("primary"
// for the main monitor, "secondary" for the first other one) and a
// rectangle in fractions of its usable area:
//  - rules.json, next to this file (dotfiles.desktop.windowPlacement): every
//    window of a class, always.
//  - one-time requests: a launcher (like apple-dev) writes
//    $XDG_RUNTIME_DIR/window-placement-once.json just before it opens windows:
//    [{ "class": "codium" | "title": "iPhone", "expires": <unix ms>,
//       "connector": "primary", "x": 0, "y": 0, "width": 0.5, "height": 1,
//       "minimize": false }]   (minimize: place it, then minimize it)
//    The next window that matches takes the request (it is then used up).
//    They win over rules.json.
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import Meta from 'gi://Meta';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

// Chromium/Electron apps (Brave, Vesktop) restore their own saved size and
// position a moment after they appear, sometimes seconds later at login when
// the machine is busy. So the window is placed again at these delays, unless
// the user has started moving or resizing it by then.
const SETTLE_MS = [300, 1000, 2500, 5000];

// A window's title is often set a moment after it appears: title requests are
// looked for during this time.
const TITLE_WAIT_MS = 5000;

const ONCE_FILE = GLib.build_filenamev([GLib.get_user_runtime_dir(), 'window-placement-once.json']);

// Windows that already exist when the extension is first enabled are the
// autostart apps that beat the extension at login. This flag lives as long as
// GNOME Shell does, so windows are NOT moved again when the extension is
// re-enabled after the screen is unlocked.
let firstEnable = true;

export default class WindowPlacement extends Extension {
    enable() {
        const [, bytes] = this.dir.get_child('rules.json').load_contents(null);
        const rules = JSON.parse(new TextDecoder().decode(bytes));
        this._rules = new Map(
            Object.entries(rules).map(([cls, rule]) => [cls.toLowerCase(), rule]));
        this._timeouts = new Set();
        this._grabbed = new WeakSet();
        this._chosen = new WeakMap(); // window -> the rule it was placed by
        this._createdId = global.display.connect('window-created',
            (_display, win) => this._watch(win));
        this._grabId = global.display.connect('grab-op-begin',
            (_display, win) => win && this._grabbed.add(win));

        if (firstEnable) {
            firstEnable = false;
            for (const actor of global.get_window_actors())
                this._handle(actor.meta_window);
        }
    }

    disable() {
        global.display.disconnect(this._createdId);
        global.display.disconnect(this._grabId);
        for (const id of this._timeouts)
            GLib.source_remove(id);
        this._timeouts = null;
        this._rules = null;
        this._grabbed = null;
        this._chosen = null;
    }

    _isMain(win) {
        // Main windows only: no dialogs, popups or windows owned by another.
        return win.get_window_type() === Meta.WindowType.NORMAL && !win.get_transient_for();
    }

    _ruleFor(win) {
        const cls = win.get_wm_class();
        return cls ? this._rules.get(cls.toLowerCase()) ?? null : null;
    }

    // Takes (uses up) the first unexpired one-time request matching the window.
    _takeOnce(win) {
        let requests;
        try {
            const [, bytes] = Gio.File.new_for_path(ONCE_FILE).load_contents(null);
            requests = JSON.parse(new TextDecoder().decode(bytes));
        } catch {
            return null; // no requests
        }
        if (!Array.isArray(requests))
            return null;
        const now = Date.now();
        const cls = (win.get_wm_class() ?? '').toLowerCase();
        const title = (win.get_title() ?? '').toLowerCase();
        const live = requests.filter(r => (r.expires ?? 0) > now);
        const i = live.findIndex(r =>
            (r.class && r.class.toLowerCase() === cls) ||
            (r.title && title.startsWith(r.title.toLowerCase())));
        if (i < 0) {
            // Shows the class and title to write a request for.
            if (live.length)
                console.log(`window-placement: no request matches ${cls} "${title}"`);
            if (live.length !== requests.length)
                this._writeOnce(live);
            return null;
        }
        const [rule] = live.splice(i, 1);
        this._writeOnce(live);
        return rule;
    }

    _writeOnce(requests) {
        try {
            if (requests.length === 0)
                Gio.File.new_for_path(ONCE_FILE).delete(null);
            else
                GLib.file_set_contents(ONCE_FILE, JSON.stringify(requests));
        } catch {}
    }

    _watch(win) {
        const actor = win.get_compositor_private();
        if (!actor)
            return;
        // The class is only certain once the window has drawn its first frame.
        const id = actor.connect('first-frame', () => {
            actor.disconnect(id);
            this._handle(win);
            this._watchTitle(win);
        });
    }

    // A one-time request by title may only match once the app has set it.
    _watchTitle(win) {
        if (!this._isMain(win))
            return;
        const id = win.connect('notify::title', () => {
            const rule = this._takeOnce(win);
            if (rule)
                this._apply(win, rule);
        });
        const timeout = GLib.timeout_add(GLib.PRIORITY_DEFAULT, TITLE_WAIT_MS, () => {
            this._timeouts?.delete(timeout);
            try {
                win.disconnect(id);
            } catch {} // the window is already gone
            return GLib.SOURCE_REMOVE;
        });
        this._timeouts.add(timeout);
    }

    _handle(win) {
        if (!this._isMain(win))
            return;
        const rule = this._takeOnce(win) ?? this._ruleFor(win);
        if (rule)
            this._apply(win, rule);
    }

    _apply(win, rule) {
        console.log(`window-placement: ${win.get_wm_class()} "${win.get_title()}" -> ${rule.connector}`);
        this._chosen.set(win, rule);
        this._place(win, rule);
        // "minimize": true opens the window out of the way (a tool the user
        // needs running but not in front, e.g. Blender for the AI agents).
        if (rule.minimize)
            win.minimize();
        for (const ms of SETTLE_MS) {
            const timeout = GLib.timeout_add(GLib.PRIORITY_DEFAULT, ms, () => {
                this._timeouts?.delete(timeout);
                // Only the latest rule for this window, and not once the user
                // has moved or resized it.
                if (this._chosen?.get(win) === rule && !this._grabbed.has(win) &&
                    win.get_compositor_private())
                    this._place(win, rule);
                return GLib.SOURCE_REMOVE;
            });
            this._timeouts.add(timeout);
        }
    }

    _monitorFor(connector) {
        const primary = global.display.get_primary_monitor();
        if (connector === 'primary')
            return primary;
        // The first monitor that isn't the main one (the main one if there is
        // only one), so launchers need no connector names.
        if (connector === 'secondary') {
            for (let i = 0; i < global.display.get_n_monitors(); i++) {
                if (i !== primary)
                    return i;
            }
            return primary;
        }
        return global.backend.get_monitor_manager().get_monitor_for_connector(connector);
    }

    _place(win, rule) {
        const monitor = this._monitorFor(rule.connector);
        if (monitor < 0 || win.is_fullscreen())
            return; // that monitor isn't connected: leave the window alone
        if (win.is_maximized())
            win.unmaximize();
        const area = Main.layoutManager.getWorkAreaForMonitor(monitor);
        const x = area.x + Math.round((rule.x ?? 0) * area.width);
        const y = area.y + Math.round((rule.y ?? 0) * area.height);
        const w = Math.round((rule.width ?? 1) * area.width);
        const h = Math.round((rule.height ?? 1) * area.height);
        const now = win.get_frame_rect();
        if (now.x === x && now.y === y && now.width === w && now.height === h)
            return;
        if (win.get_monitor() !== monitor)
            win.move_to_monitor(monitor);
        win.move_resize_frame(false, x, y, w, h);
    }
}
