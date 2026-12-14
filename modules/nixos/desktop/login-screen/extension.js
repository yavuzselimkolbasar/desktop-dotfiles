// Login screen (GDM) tweaks. Runs only in GDM's own GNOME Shell ("gdm" mode).
//  1. When there is exactly one user, it is picked right away, so the screen
//     opens on the password box: type the password, press Enter, done.
//     (GNOME otherwise shows a list with that one user, which needs an extra
//     click or Enter first.)
//  2. The wallpaper (GDM's org.gnome.desktop.background settings) is drawn
//     behind the login box, instead of GNOME's plain dark background.
import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import St from 'gi://St';
import * as Background from 'resource:///org/gnome/shell/ui/background.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

export default class LoginScreen extends Extension {
    enable() {
        this._bgManagers = [];
        this._idle = 0;
        // The login box may be created just after the extension loads.
        this._wait = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 100, () => {
            const dialog = Main.screenShield?._dialog;
            if (!dialog?._userList)
                return GLib.SOURCE_CONTINUE;
            this._wait = 0;
            this._setup(dialog);
            return GLib.SOURCE_REMOVE;
        });
    }

    disable() {
        if (this._wait)
            GLib.source_remove(this._wait);
        if (this._idle)
            GLib.source_remove(this._idle);
        this._wait = this._idle = 0;
        if (this._dialog) {
            this._dialog._showUserList = this._origShowUserList;
            this._dialog._userList.disconnectObject(this);
        }
        this._dialog = null;
        Main.layoutManager.disconnectObject(this);
        this._destroyBackgrounds();
        this._backgroundGroup?.destroy();
        this._backgroundGroup = null;
    }

    _setup(dialog) {
        this._dialog = dialog;

        // 1. Skip the one-person user list.
        this._origShowUserList = dialog._showUserList;
        const ext = this;
        dialog._showUserList = function (...args) {
            const ret = ext._origShowUserList.apply(this, args);
            ext._queuePickOnlyUser();
            return ret;
        };
        // The list fills in a moment after the screen appears.
        dialog._userList.connectObject('item-added', () => this._queuePickOnlyUser(), this);
        this._queuePickOnlyUser();

        // 2. Wallpaper behind everything on the login screen.
        this._backgroundGroup = new Clutter.Actor();
        Main.screenShield._lockDialogGroup.insert_child_at_index(this._backgroundGroup, 0);
        Main.layoutManager.connectObject('monitors-changed', () => this._updateBackgrounds(), this);
        this._updateBackgrounds();
    }

    _queuePickOnlyUser() {
        // Let GNOME finish showing the list first, as if it were clicked.
        if (this._idle)
            return;
        this._idle = GLib.idle_add(GLib.PRIORITY_DEFAULT, () => {
            this._idle = 0;
            this._pickOnlyUser();
            return GLib.SOURCE_REMOVE;
        });
    }

    _pickOnlyUser() {
        const dialog = this._dialog;
        if (!dialog || dialog._user || !dialog._userSelectionBox?.visible)
            return; // a user is already picked, or the list isn't showing
        const list = dialog._userList;
        if (list.numItems() !== 1)
            return;
        const [item] = list._items.values();
        dialog._onUserListActivated(item);
    }

    _destroyBackgrounds() {
        for (const manager of this._bgManagers)
            manager.destroy();
        this._bgManagers = [];
        this._backgroundGroup?.destroy_all_children();
    }

    _updateBackgrounds() {
        this._destroyBackgrounds();
        Main.layoutManager.monitors.forEach((monitor, monitorIndex) => {
            const widget = new St.Widget({
                x: monitor.x,
                y: monitor.y,
                width: monitor.width,
                height: monitor.height,
            });
            this._bgManagers.push(new Background.BackgroundManager({
                container: widget,
                monitorIndex,
                controlPosition: false,
            }));
            this._backgroundGroup.add_child(widget);
        });
    }
}
