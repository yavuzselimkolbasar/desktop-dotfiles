# Vakt-i Salah: prayer times from Diyanet, with a warning before each prayer.
# Built here instead of using the Flathub app, with tray-only.patch:
#   --hidden     starts in the tray only (used at login), no window
#   closing      the window hides it; the app and its timer keep running
#   the warning  is a notification and a sound, no window popping up
# Upstream has no Cargo.lock. This one was resolved from exactly the crate
# versions Flathub builds the same release with (its cargo-sources.json).
# Used by ../packages.nix (app + autostart) and by the app firewall
# (modules/nixos/security/app-firewall.nix), so both see the same store path.
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  blueprint-compiler,
  gettext,
  wrapGAppsHook4,
  gtk4,
  libadwaita,
  alsa-lib,
  dbus,
}:

rustPlatform.buildRustPackage rec {
  pname = "vaktisalah-gtk-rs";
  version = "2.5.1";

  src = fetchFromGitHub {
    owner = "eminfedar";
    repo = "vaktisalah-gtk-rs";
    tag = "v${version}";
    hash = "sha256-+6caDFWlp9cXAoDLbZG8jC+Yrb8lDENnk2vOx9Z6gKg=";
  };

  cargoLock.lockFile = ./Cargo.lock;
  patches = [ ./tray-only.patch ];

  postPatch = ''
    ln -s ${./Cargo.lock} Cargo.lock
    # Translations are installed next to the program, not in /usr/share.
    substituteInPlace src/main.rs --replace-fail "@localedir@" "$out/share/locale"
  '';

  nativeBuildInputs = [
    pkg-config
    blueprint-compiler # the window layout (ui/*.blp) is compiled at build time
    gettext # build.rs compiles the translations with msgfmt
    wrapGAppsHook4
  ];

  buildInputs = [
    gtk4
    libadwaita
    alsa-lib # the warning sound
    dbus # the tray icon
  ];

  postInstall = ''
    install -Dm644 export/io.github.eminfedar.vaktisalah-gtk-rs.desktop -t $out/share/applications
    install -Dm644 export/io.github.eminfedar.vaktisalah-gtk-rs.svg -t $out/share/icons/hicolor/scalable/apps
    install -Dm644 export/io.github.eminfedar.vaktisalah-gtk-rs-symbolic.svg -t $out/share/icons/hicolor/symbolic/apps
    install -Dm644 export/io.github.eminfedar.vaktisalah-gtk-rs.png -t $out/share/icons/hicolor/128x128/apps
    for mo in po/output/*/LC_MESSAGES/*.mo; do
      lang=$(basename "$(dirname "$(dirname "$mo")")")
      install -Dm644 "$mo" -t "$out/share/locale/$lang/LC_MESSAGES"
    done
  '';

  meta = {
    description = "Islamic prayer times with a warning before each prayer";
    homepage = "https://github.com/eminfedar/vaktisalah-gtk-rs";
    license = lib.licenses.mit;
    mainProgram = "vaktisalah-gtk-rs";
    platforms = lib.platforms.linux;
  };
}
