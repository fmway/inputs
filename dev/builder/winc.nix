{ lib
, stdenv
, craneLib
, pkg-config
, autoPatchelfHook
, desktop-file-utils
, wayland-scanner
, librsvg
, fontconfig
, libxkbcommon
, libx11
, libxcb
, libxcursor
, libxi
, libxrandr
, wayland
, source
, ...
}: let
  version = lib.trim (builtins.readFile "${source}/VERSION");

  serverSystem = {
    "x86_64-linux" = "Linux-x86_64";
    "aarch64-linux" = "Linux-aarch64";
  }.${stdenv.hostPlatform.system};

  cargoVendorDir = craneLib.vendorCargoDeps {
    src = craneLib.cleanCargoSource source;
  };

  commonArgs = {
    pname = "winc";
    inherit version cargoVendorDir;

    src = source;
    cargoExtraArgs = "--locked -p winc -p winc-pty -p winc-server";

    strictDeps = true;
    doCheck = false;

    nativeBuildInputs = [
      autoPatchelfHook
      pkg-config
      desktop-file-utils
      librsvg
      wayland-scanner
    ];

    buildInputs = [
      stdenv.cc.cc.lib
      fontconfig
      libxkbcommon
      libx11
      libxcb
      libxcursor
      libxi
      libxrandr
      wayland
    ];

    runtimeDependencies = [
      fontconfig.lib
      libxkbcommon
      libx11
      libxcb
      libxcursor
      libxi
      libxrandr
      wayland
    ];

    postInstall = ''
      install -Dm644 $src/release/linux/winc.desktop \
        $out/share/applications/winc.desktop
      substituteInPlace $out/share/applications/winc.desktop \
        --replace-fail "Exec=$pname" "Exec=$out/bin/$pname"
      install -Dm644 $src/release/linux/winc-url-handler.desktop \
        $out/share/applications/winc-url-handler.desktop

      install -Dm644 $src/release/linux/winc.xml \
        $out/share/mime/packages/winc.xml
      install -Dm644 $src/crates/winc-app/assets/file-icons/project.svg \
        $out/share/icons/hicolor/scalable/mimetypes/application-x-winc-project.svg

      install -Dm644 \
        $src/release/linux/file-manager/winc-open-file.desktop \
        $src/release/linux/file-manager/winc-open-folder.desktop \
        -t $out/share/kio/servicemenus
      install -Dm644 \
        $src/release/linux/file-manager/winc-open-current-folder.nemo_action \
        $src/release/linux/file-manager/winc-open-file.nemo_action \
        $src/release/linux/file-manager/winc-open-folder.nemo_action \
        -t $out/share/nemo/actions

      rsvg-convert -w 256 -h 256 -o $TMPDIR/winc.png \
        $src/crates/winc-app/assets/icon.svg
      install -Dm644 $TMPDIR/winc.png \
        $out/share/icons/hicolor/256x256/apps/winc.png

      install -Dm755 $out/bin/winc-server \
        $out/lib/winc/winc-server-${serverSystem}
      rm $out/bin/winc-server

      install -Dm644 $src/LICENSE $src/NOTICE -t $out/share/doc/$pname

      desktop-file-validate $out/share/applications/winc.desktop
      desktop-file-validate $out/share/applications/winc-url-handler.desktop
    '';

    meta = {
      description = "A lighter, faster desktop code editor";
      homepage = "https://winc.si";
      license = lib.licenses.gpl3Plus;
      mainProgram = "winc";
      platforms = [ "x86_64-linux" "aarch64-linux" ];
    };
  };

  depsArgs = removeAttrs commonArgs [ "postInstall" "meta" ];
in craneLib.buildPackage (commonArgs // {
  cargoArtifacts = craneLib.buildDepsOnly depsArgs;
})
