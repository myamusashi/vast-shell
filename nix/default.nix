{
    lib,
    makeWrapper,
    runCommand,
    stdenv,
    gnugrep,
    findutils,
    gnused,
    gawk,
    libnotify,
    gpu-screen-recorder,
    another-ripple,
    m3Shapes,
    util-linux,
    wl-clipboard,
    ffmpeg,
    foot,
    pinentry-curses,
    polkit,
    hyprland,
    tesseract,
    ocrLanguages ? ["eng"],
    qt6,
    callPackage,
    version ? "0.1.0",
    revision ? "unknown",
}: let
    app2unit = callPackage ./packages/app2unit.nix {};
    vastPlugin = callPackage ./plugins/vastPlugin.nix {};
    ocrTesseract = tesseract.override {
        enableLanguages = ocrLanguages;
    };
    vast-share-picker =
        runCommand "vast-share-picker-${version}" {
            nativeBuildInputs = [makeWrapper];
        } ''
            install -Dm755 ${vastPlugin}/bin/vast-share-picker $out/libexec/vast-share-picker
            makeWrapper $out/libexec/vast-share-picker $out/bin/vast-share-picker \
                --prefix QT_PLUGIN_PATH : "${qt6.qtbase}/${qt6.qtbase.qtPluginPrefix}"
        '';
    pinentry-vast = runCommand "pinentry-vast-${version}" {
        nativeBuildInputs = [makeWrapper];
        meta = with lib; {
            description = "GPG Pinentry and SSH_ASKPASS frontend for vast-shell";
            license = licenses.gpl3Only;
            mainProgram = "pinentry-vast";
            platforms = platforms.linux;
        };
    } ''
        install -Dm755 ${vastPlugin}/bin/pinentry-vast $out/libexec/pinentry-vast
        makeWrapper $out/libexec/pinentry-vast $out/bin/pinentry-vast \
            --prefix QT_PLUGIN_PATH : "${qt6.qtbase}/${qt6.qtbase.qtPluginPrefix}" \
            --suffix PATH : "${lib.makeBinPath [pinentry-curses]}"
        makeWrapper $out/libexec/pinentry-vast $out/bin/vast-askpass \
            --add-flags "--askpass" \
            --prefix QT_PLUGIN_PATH : "${qt6.qtbase}/${qt6.qtbase.qtPluginPrefix}"
    '';
    vastctl = callPackage ./packages/vastctl.nix {};
    quickshell = callPackage ./packages/quickshell.nix {};
    m3Shapes-pkgs = m3Shapes.packages.${stdenv.hostPlatform.system}.default;
    another-ripple-pkg = another-ripple.packages.${stdenv.hostPlatform.system}.default;

    runtimeDeps = [
        findutils
        gnugrep
        gawk
        gnused
        util-linux
        libnotify
        polkit
        wl-clipboard
        gpu-screen-recorder
        ffmpeg
        foot
        hyprland
    ];

    vast-shell = stdenv.mkDerivation {
        pname = "vast-shell";
        inherit version;
        src = ../.;

        nativeBuildInputs = [
            makeWrapper
            qt6.qtshadertools
            qt6.qttools
        ];

        postPatch = ''
            substituteInPlace Qml/shell.qml \
              --replace-fail 'ShellRoot {' 'ShellRoot { settings.watchFiles: false'
        '';

        dontWrapQtApps = true;

        buildPhase = ''
            runHook preBuild

            echo "Compile Translations..."
            if [ -d "translations" ]; then
                ${qt6.qttools}/bin/lrelease translations/*.ts
            fi

            echo "Cleaning old shaders..."
            find Assets/shaders -name "*.qsb" -delete

            echo "Compile shaders..."
            for src in Assets/shaders/transitions/*.frag Assets/shaders/*.frag; do
                [ -e "$src" ] || continue
                echo "Compiling $(basename "$src")..."
                ${qt6.qtshadertools}/bin/qsb \
                    --glsl "150,330,300 es" --hlsl 50 --msl 12 \
                    -o "''${src}.qsb" \
                       "$src"
            done
            runHook postBuild
        '';

        installPhase = ''
            runHook preInstall

            wrapperDirectoryArguments=(
                --set VAST_SHELL_DIRECTORY "$out/share/quickshell"
            )

            mkdir -p $out/share/quickshell
            shopt -s extglob
            cp -r !(build|packaging) $out/share/quickshell/ 2>/dev/null || true

            install -Dm755 ${app2unit}/bin/app2unit $out/bin/app2unit

            install -Dm755 ${vastPlugin}/bin/vast-share-picker $out/libexec/vast-share-picker
            makeWrapper $out/libexec/vast-share-picker $out/bin/vast-share-picker \
                --prefix QT_PLUGIN_PATH : "${qt6.qtbase}/${qt6.qtbase.qtPluginPrefix}"

            install -Dm755 ${vastPlugin}/bin/pinentry-vast $out/libexec/pinentry-vast
            makeWrapper $out/libexec/pinentry-vast $out/bin/pinentry-vast \
                --prefix QT_PLUGIN_PATH : "${qt6.qtbase}/${qt6.qtbase.qtPluginPrefix}" \
                --suffix PATH : "${lib.makeBinPath [pinentry-curses]}"
            makeWrapper $out/libexec/pinentry-vast $out/bin/vast-askpass \
                --add-flags "--askpass" \
                --prefix QT_PLUGIN_PATH : "${qt6.qtbase}/${qt6.qtbase.qtPluginPrefix}"

            cp -r ${vastctl}/share/bash-completion $out/share/ 2>/dev/null || true
            cp -r ${vastctl}/share/fish $out/share/ 2>/dev/null || true
            cp -r ${vastctl}/share/zsh $out/share/ 2>/dev/null || true
            cp -r ${vastctl}/share/nushell $out/share/ 2>/dev/null || true

            makeWrapper ${vastctl}/bin/vastctl \
              $out/bin/vastctl \
                "''${wrapperDirectoryArguments[@]}" \
                --prefix QML2_IMPORT_PATH : "$out/lib/qt-${qt6.qtbase.version}/qml" \
                --prefix QML2_IMPORT_PATH : "${another-ripple-pkg}/${qt6.qtbase.qtQmlPrefix}" \
                --prefix QML2_IMPORT_PATH : "${vastPlugin}/${qt6.qtbase.qtQmlPrefix}" \
                --prefix PATH : ${lib.makeBinPath (runtimeDeps ++ [app2unit])} \
                --suffix PATH : ${lib.makeBinPath [qt6.qtdeclarative]} \
                --suffix PATH : /run/current-system/sw/bin \

            makeWrapper ${quickshell}/bin/quickshell \
              $out/bin/qs \
                "''${wrapperDirectoryArguments[@]}" \
                --set VAST_SHELL_VERSION ${version} \
                --set VAST_SHELL_REVISION ${revision} \
                --set-default TESSDATA_PREFIX "${ocrTesseract}/share/tessdata" \
                --set QT_MEDIA_BACKEND ffmpeg \
                --set-default QT_FFMPEG_DECODING_HW_DEVICE_TYPES vaapi \
                --set-default QT_FFMPEG_ENCODING_HW_DEVICE_TYPES vaapi \
                --prefix QT_LOGGING_RULES ";" "qt.qpa.wayland.textinput.warning=false" \
                --prefix QML2_IMPORT_PATH : "$out/lib/qt-${qt6.qtbase.version}/qml" \
                --prefix QML2_IMPORT_PATH : "${qt6.qtmultimedia}/${qt6.qtbase.qtQmlPrefix}" \
                --prefix QML2_IMPORT_PATH : "${another-ripple-pkg}/${qt6.qtbase.qtQmlPrefix}" \
                --prefix QML2_IMPORT_PATH : "${vastPlugin}/${qt6.qtbase.qtQmlPrefix}" \
                --prefix QT_PLUGIN_PATH : "${qt6.qtmultimedia}/${qt6.qtbase.qtPluginPrefix}" \
                --prefix PATH : ${lib.makeBinPath runtimeDeps} \
                --suffix PATH : /run/current-system/sw/bin \

            makeWrapper ${quickshell}/bin/quickshell \
              $out/bin/quickshell \
                "''${wrapperDirectoryArguments[@]}" \
                --set VAST_SHELL_VERSION ${version} \
                --set VAST_SHELL_REVISION ${revision} \
                --set-default TESSDATA_PREFIX "${ocrTesseract}/share/tessdata" \
                --set QT_MEDIA_BACKEND ffmpeg \
                --set-default QT_FFMPEG_DECODING_HW_DEVICE_TYPES vaapi \
                --set-default QT_FFMPEG_ENCODING_HW_DEVICE_TYPES vaapi \
                --prefix QT_LOGGING_RULES ";" "qt.qpa.wayland.textinput.warning=false" \
                --prefix QML2_IMPORT_PATH : "$out/lib/qt-${qt6.qtbase.version}/qml" \
                --prefix QML2_IMPORT_PATH : "${qt6.qtmultimedia}/${qt6.qtbase.qtQmlPrefix}" \
                --prefix QML2_IMPORT_PATH : "${another-ripple-pkg}/${qt6.qtbase.qtQmlPrefix}" \
                --prefix QML2_IMPORT_PATH : "${vastPlugin}/${qt6.qtbase.qtQmlPrefix}" \
                --prefix QT_PLUGIN_PATH : "${qt6.qtmultimedia}/${qt6.qtbase.qtPluginPrefix}" \
                --prefix PATH : ${lib.makeBinPath runtimeDeps} \
                --suffix PATH : /run/current-system/sw/bin \

            mkdir -p "$out/share/applications"
            installDesktopLauncher() {
                local desktopId="$1" name="$2" target="$3" categories="$4"
                cat > "$out/share/applications/$desktopId.desktop" <<EOF
            [Desktop Entry]
            Type=Application
            Name=$name
            Exec=$out/bin/qs ipc --path $out/share/quickshell/Qml call $target open
            Icon=org.quickshell
            Terminal=false
            StartupNotify=false
            Categories=$categories
            EOF
            }

            installDesktopLauncher vast-shell-settings "Vast Shell Settings" settings "Settings;DesktopSettings;"
            installDesktopLauncher vast-shell-system-monitor "System Monitor" systemMonitor "System;Monitor;"

            install -Dm644 ${quickshell}/share/icons/hicolor/scalable/apps/org.quickshell.svg \
                "$out/share/icons/hicolor/scalable/apps/org.quickshell.svg"

            mkdir -p $out/${qt6.qtbase.qtQmlPrefix}
            if [ -d "${m3Shapes-pkgs}/${qt6.qtbase.qtQmlPrefix}" ]; then
              cp -r ${m3Shapes-pkgs}/${qt6.qtbase.qtQmlPrefix}/* $out/${qt6.qtbase.qtQmlPrefix}
            fi
            if [ -d "${another-ripple-pkg}/${qt6.qtbase.qtQmlPrefix}" ]; then
              cp -r ${another-ripple-pkg}/${qt6.qtbase.qtQmlPrefix}/* $out/${qt6.qtbase.qtQmlPrefix}
            fi
            if [ -d "${vastPlugin}/${qt6.qtbase.qtQmlPrefix}" ]; then
              cp -r ${vastPlugin}/${qt6.qtbase.qtQmlPrefix}/* $out/${qt6.qtbase.qtQmlPrefix}
            fi

            runHook postInstall
        '';
    };
in {
    inherit
        vastctl
        vastPlugin
        vast-share-picker
        pinentry-vast
        app2unit
        runtimeDeps
        ;
    default = vast-shell;
}
