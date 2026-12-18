# Vakt-i Salah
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
    blueprint-compiler
    gettext
    wrapGAppsHook4
  ];

  buildInputs = [
    gtk4
    libadwaita
    alsa-lib
    dbus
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
