// Opens chosen apps at a fixed place on a fixed monitor
// (dotfiles.desktop.windowPlacement). GNOME has no window rules of its own.
// rules.json, next to this file, maps a window class to a monitor connector
// and a rectangle in fractions of that monitor's usable area.
import GLib from 'gi://GLib';
import Meta from 'gi://Meta';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

// Chromium/Electron apps (Brave, Vesktop) restore their own saved size and
// position a moment after they appear, sometimes seconds later at login when
// the machine is busy. So the window is placed again at these delays, unless
// the user has started moving or resizing it by then.
const SETTLE_MS = [300, 1000, 2500, 5000];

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
    }

    _ruleFor(win) {
        // Main windows only: no dialogs, popups or windows owned by another.
        if (win.get_window_type() !== Meta.WindowType.NORMAL || win.get_transient_for())
            return null;
        const cls = win.get_wm_class();
        return cls ? this._rules.get(cls.toLowerCase()) ?? null : null;
    }

    _watch(win) {
        const actor = win.get_compositor_private();
        if (!actor)
            return;
        // The class is only certain once the window has drawn its first frame.
        const id = actor.connect('first-frame', () => {
            actor.disconnect(id);
            this._handle(win);
        });
    }

    _handle(win) {
        const rule = this._ruleFor(win);
        if (!rule)
            return;
        console.log(`window-placement: ${win.get_wm_class()} -> ${rule.connector}`);
        this._place(win, rule);
        for (const ms of SETTLE_MS) {
            const timeout = GLib.timeout_add(GLib.PRIORITY_DEFAULT, ms, () => {
                this._timeouts?.delete(timeout);
                if (this._grabbed && !this._grabbed.has(win) && win.get_compositor_private())
                    this._place(win, rule);
                return GLib.SOURCE_REMOVE;
            });
            this._timeouts.add(timeout);
        }
    }

    _place(win, rule) {
        const monitor = global.backend.get_monitor_manager()
            .get_monitor_for_connector(rule.connector);
        if (monitor < 0 || win.is_fullscreen())
            return; // that monitor isn't connected: leave the window alone
        if (win.is_maximized())
            win.unmaximize();
        const area = Main.layoutManager.getWorkAreaForMonitor(monitor);
        const x = area.x + Math.round(rule.x * area.width);
        const y = area.y + Math.round(rule.y * area.height);
        const w = Math.round(rule.width * area.width);
        const h = Math.round(rule.height * area.height);
        const now = win.get_frame_rect();
        if (now.x === x && now.y === y && now.width === w && now.height === h)
            return;
        if (win.get_monitor() !== monitor)
            win.move_to_monitor(monitor);
        win.move_resize_frame(false, x, y, w, h);
    }
}
