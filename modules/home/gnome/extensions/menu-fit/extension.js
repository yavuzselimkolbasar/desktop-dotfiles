// Keeps the start menu (ArcMenu) as wide as the row of taskbar icons under it
// (Dash to Panel: the menu button plus the app icons), plus a little. The row
// grows and shrinks as apps open and close, and the menu follows.
// ArcMenu only has a fixed width setting, so this sets that setting.
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const ARCMENU = 'arcmenu@arcmenu.com';
const EXTRA = 48; // how much wider than the icon row, in pixels
const MIN_WIDTH = 505; // never narrower than ArcMenu's own default (AZ layout)
const BASE_WIDTH = 505; // the width ArcMenu adds the adjustment to (AZ layout)
const DEBOUNCE_MS = 250;

export default class MenuFit extends Extension {
    enable() {
        this._signals = [];
        this._timeout = 0;
        this._settings = null;
        if (global.dashToPanel) {
            const id = global.dashToPanel.connect('panels-created', () => this._hook());
            this._signals.push([global.dashToPanel, id]);
        }
        // ArcMenu and Dash to Panel may load after this extension.
        const id = Main.extensionManager.connect('extension-state-changed', () => this._hook());
        this._signals.push([Main.extensionManager, id]);
        this._hook();
    }

    disable() {
        this._unhookActors();
        for (const [obj, id] of this._signals)
            obj.disconnect(id);
        this._signals = null;
        if (this._timeout)
            GLib.source_remove(this._timeout);
        this._timeout = 0;
        this._settings = null;
    }

    _arcSettings() {
        if (this._settings)
            return this._settings;
        const ext = Main.extensionManager.lookup(ARCMENU);
        if (!ext?.dir)
            return null;
        const source = Gio.SettingsSchemaSource.new_from_directory(
            ext.dir.get_child('schemas').get_path(),
            Gio.SettingsSchemaSource.get_default(), false);
        const schema = source.lookup('org.gnome.shell.extensions.arcmenu', true);
        this._settings = schema ? new Gio.Settings({settings_schema: schema}) : null;
        return this._settings;
    }

    _unhookActors() {
        for (const [actor, id] of this._actorSignals ?? []) {
            try {
                actor.disconnect(id);
            } catch {} // the actor was already destroyed
        }
        this._actorSignals = [];
    }

    _hook() {
        const panels = global.dashToPanel?.panels;
        const panel = panels?.find(p => p.isPrimary) ?? panels?.[0];
        const box = panel?.taskbar?._box;
        const left = panel?._leftBox;
        if (!box || !left || (this._box === box && this._left === left))
            return;
        this._unhookActors();
        this._box = box;
        this._left = left;
        for (const actor of [box, left]) {
            this._actorSignals.push([actor,
                actor.connect('notify::allocation', () => this._queue())]);
            this._actorSignals.push([actor,
                actor.connect('destroy', () => {
                    this._box = this._left = null;
                })]);
        }
        this._queue();
    }

    _queue() {
        if (this._timeout)
            return;
        this._timeout = GLib.timeout_add(GLib.PRIORITY_DEFAULT, DEBOUNCE_MS, () => {
            this._timeout = 0;
            this._update();
            return GLib.SOURCE_REMOVE;
        });
    }

    _update() {
        const settings = this._arcSettings();
        if (!settings || !this._box || !this._left)
            return;
        const [lx] = this._left.get_transformed_position();
        const [bx] = this._box.get_transformed_position();
        const [bw] = this._box.get_transformed_size();
        const start = Math.min(lx, bx);
        const end = bx + bw;
        if (!(end > start))
            return;
        const width = Math.max(MIN_WIDTH, Math.round(end - start + EXTRA));
        const adjustment = width - BASE_WIDTH;
        // Small changes aren't worth a menu re-layout.
        if (Math.abs(settings.get_int('menu-width-adjustment') - adjustment) >= 8)
            settings.set_int('menu-width-adjustment', adjustment);
    }
}
