// A Mullvad VPN switch in GNOME's quick settings (the menu at the top right).
// Mullvad doesn't go through NetworkManager, so GNOME's own VPN switch never
// shows it. This one asks Mullvad's own command (`mullvad`, a fixed Nix store
// path put in by default.nix) for the state and follows its changes with
// `mullvad status listen`; clicking connects or disconnects. Nothing else runs.
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import {QuickMenuToggle, SystemIndicator} from 'resource:///org/gnome/shell/ui/quickSettings.js';

const MULLVAD = '@mullvad@';
const RETRY_SECONDS = 5; // when the daemon isn't running (yet)

const LABELS = {
    connected: 'Connected',
    connecting: 'Connecting…',
    disconnecting: 'Disconnecting…',
    disconnected: 'Off',
    error: 'Blocked (error)',
    unknown: 'Service not running',
};
const ICONS = {
    connected: 'network-vpn-symbolic',
    connecting: 'network-vpn-acquiring-symbolic',
    disconnecting: 'network-vpn-acquiring-symbolic',
    error: 'network-vpn-disabled-symbolic',
};

// One line of `mullvad status --json` (or a plain-text line as a fallback).
function parseState(line) {
    line = line.trim();
    if (!line)
        return null;
    try {
        const obj = JSON.parse(line);
        let state = obj.state ?? (typeof obj === 'string' ? obj : Object.keys(obj)[0]);
        state = String(state).toLowerCase();
        const details = obj.details ?? obj[Object.keys(obj)[0]] ?? {};
        const loc = details.location ?? {};
        const place = [loc.city, loc.country].filter(Boolean).join(', ');
        return {state, place};
    } catch {
        const word = line.split(/[\s:]/)[0].toLowerCase();
        if (word in LABELS)
            return {state: word, place: ''};
        return word === 'blocked' ? {state: 'error', place: ''} : null;
    }
}

const MullvadToggle = GObject.registerClass(
class MullvadToggle extends QuickMenuToggle {
    _init() {
        super._init({title: 'Mullvad VPN', iconName: 'network-vpn-symbolic', toggleMode: false});
        this.menu.setHeader('network-vpn-symbolic', 'Mullvad VPN');
        this.menu.addAction('Open Mullvad VPN', () => {
            Gio.DesktopAppInfo.new('mullvad-vpn.desktop')?.launch([], null);
            Main.panel.closeQuickSettings();
        });
        this._state = 'unknown';
        this.connect('clicked', () => this._flip());
    }

    setState({state, place}) {
        this._state = state;
        const on = state === 'connected' || state === 'connecting';
        this.checked = on || state === 'error';
        this.iconName = ICONS[state] ?? 'network-vpn-disabled-symbolic';
        this.subtitle = state === 'connected' && place ? place : (LABELS[state] ?? state);
        this.reactive = state !== 'unknown';
    }

    _flip() {
        const off = this._state === 'disconnected' || this._state === 'unknown';
        const args = [MULLVAD, off ? 'connect' : 'disconnect'];
        try {
            Gio.Subprocess.new(args, Gio.SubprocessFlags.STDOUT_SILENCE | Gio.SubprocessFlags.STDERR_SILENCE);
        } catch (e) {
            logError(e, 'mullvad-toggle');
        }
    }
});

const MullvadIndicator = GObject.registerClass(
class MullvadIndicator extends SystemIndicator {
    _init() {
        super._init();
        this._icon = this._addIndicator();
        this._icon.iconName = 'network-vpn-symbolic';
        this._icon.visible = false; // the top-bar icon shows only while connected
        this.toggle = new MullvadToggle();
        this.quickSettingsItems.push(this.toggle);
    }

    setState(s) {
        this.toggle.setState(s);
        this._icon.visible = s.state === 'connected';
    }
});

export default class MullvadToggleExtension extends Extension {
    enable() {
        this._indicator = new MullvadIndicator();
        Main.panel.statusArea.quickSettings.addExternalIndicator(this._indicator);
        this._indicator.setState({state: 'unknown', place: ''});
        this._retry = 0;
        this._listen();
    }

    disable() {
        this._cancellable?.cancel();
        this._cancellable = null;
        this._proc?.force_exit();
        this._proc = null;
        if (this._retry)
            GLib.source_remove(this._retry);
        this._retry = 0;
        this._indicator?.quickSettingsItems.forEach(item => item.destroy());
        this._indicator?.destroy();
        this._indicator = null;
    }

    // `mullvad status --json listen` prints the current state, then one line
    // per change. If it stops (daemon restarted or not running), start again.
    _listen() {
        this._cancellable = new Gio.Cancellable();
        try {
            this._proc = Gio.Subprocess.new([MULLVAD, 'status', '--json', 'listen'],
                Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE);
        } catch (e) {
            logError(e, 'mullvad-toggle');
            this._again();
            return;
        }
        // `listen` waits for the first change, so ask for the state now as well.
        this._once();
        const stream = new Gio.DataInputStream({base_stream: this._proc.get_stdout_pipe()});
        this._read(stream, this._cancellable);
        this._proc.wait_async(this._cancellable, () => {
            if (!this._indicator)
                return;
            this._indicator.setState({state: 'unknown', place: ''});
            this._again();
        });
    }

    _once() {
        try {
            const proc = Gio.Subprocess.new([MULLVAD, 'status', '--json'],
                Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE);
            proc.communicate_utf8_async(null, this._cancellable, (p, res) => {
                try {
                    const [, out] = p.communicate_utf8_finish(res);
                    const s = parseState(out ?? '');
                    if (s && this._indicator)
                        this._indicator.setState(s);
                } catch {}
            });
        } catch {}
    }

    _read(stream, cancellable) {
        stream.read_line_async(GLib.PRIORITY_DEFAULT, cancellable, (src, res) => {
            let line;
            try {
                [line] = src.read_line_finish_utf8(res);
            } catch {
                return; // cancelled
            }
            if (line === null || !this._indicator)
                return; // the process ended; wait_async restarts it
            const s = parseState(line);
            if (s)
                this._indicator.setState(s);
            this._read(stream, cancellable);
        });
    }

    _again() {
        this._proc = null;
        if (this._retry || !this._indicator)
            return;
        this._retry = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, RETRY_SECONDS, () => {
            this._retry = 0;
            if (this._indicator)
                this._listen();
            return GLib.SOURCE_REMOVE;
        });
    }
}
