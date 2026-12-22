{
    lib,
    clangStdenv,
    cmake,
    ninja,
    qt6,
    patchelf,
    mold,
    pipewire,
    ddcutil,
    tesseract,
    leptonica,
    libarchive,
    curl,
    pkg-config,
    wayland,
    wayland-scanner,
    fetchFromGitHub,
}: let
    tesseractLib = tesseract.override {
        enableLanguages = [];
    };
    material-color-utilities = fetchFromGitHub {
        owner = "material-foundation";
        repo = "material-color-utilities";
        rev = "f05459ea2170f3be610f89a4ddeee8843c2deb61";
        hash = "sha256-EQozefgSHR9SM7So2oRgsu1tSPeeZkwjS7HxJYKgWjo=";
    };

    fzy = fetchFromGitHub {
        owner = "jhawthorn";
        repo = "fzy";
        rev = "v1.1";
        hash = "sha256-ZGAt8rW21WFGuf/nE44ZrL68L/RmTYCBzuXWhidqJB8=";
    };

    yaml-cpp = fetchFromGitHub {
        owner = "jbeder";
        repo = "yaml-cpp";
        rev = "1e0876c671268661deb2628040e3959e1e9d6e69";
        hash = "sha256-w97WO3wIR7jvYY7/zCcdVkKNsP0QiU18Rtd/J8ZoH2M=";
    };
in
    clangStdenv.mkDerivation {
        pname = "vast-plugin";
        version = "1.0";
        src = ../..;

        postPatch = ''
            mkdir -p Plugins/third_party/{material-color-utilities,fzy,yaml-cpp}
            cp -r --no-preserve=mode ${material-color-utilities}/. Plugins/third_party/material-color-utilities/
            cp -r --no-preserve=mode ${fzy}/. Plugins/third_party/fzy/
            cp -r --no-preserve=mode ${yaml-cpp}/. Plugins/third_party/yaml-cpp/
        '';

        nativeBuildInputs = [
            cmake
            ninja
            qt6.wrapQtAppsHook
            patchelf
            pkg-config
            wayland-scanner
        ];

        buildInputs = [
            qt6.qtbase
            qt6.qtdeclarative
            mold
            pipewire
            ddcutil
            tesseractLib
            leptonica
            wayland
        ];

        cmakeFlags = [
            "-DCMAKE_BUILD_TYPE=Release"
            "-DCMAKE_INSTALL_PREFIX=${placeholder "out"}"
            "-DINSTALL_QMLDIR=${qt6.qtbase.qtQmlPrefix}"
            "-DCMAKE_SHARED_LINKER_FLAGS=-fuse-ld=mold"
            "-DCMAKE_MODULE_LINKER_FLAGS=-fuse-ld=mold"
        ];

        dontWrapQtApps = true;

        postInstall = ''
            VAST_DIR="$out/${qt6.qtbase.qtQmlPrefix}/Vast"
            DEPS="${lib.makeLibraryPath [
                qt6.qtbase
                qt6.qtdeclarative
                pipewire
                ddcutil
                tesseractLib
                leptonica
                libarchive
                curl
                wayland
            ]}"

            find "$VAST_DIR" -name '*.so' -print0 | while IFS= read -r -d ''' so_file; do
                echo "Patching $so_file"
                patchelf --set-rpath "$(dirname "$so_file"):$VAST_DIR/lib:$DEPS" "$so_file"
            done

            if [ -f "$out/bin/vast-share-picker" ]; then
                PICKER_DEPS="${lib.makeLibraryPath [
                qt6.qtbase
                clangStdenv.cc.cc.lib
            ]}"
                echo "Patching $out/bin/vast-share-picker"
                patchelf --set-rpath "$PICKER_DEPS" "$out/bin/vast-share-picker"
            fi

            if [ -f "$out/bin/pinentry-vast" ]; then
                PINENTRY_DEPS="${lib.makeLibraryPath [
                qt6.qtbase
                clangStdenv.cc.cc.lib
            ]}"
                echo "Patching $out/bin/pinentry-vast"
                patchelf --set-rpath "$PINENTRY_DEPS" "$out/bin/pinentry-vast"
            fi
        '';

        meta = with lib; {
            description = "Vast QML modules for Quickshell";
            license = licenses.gpl3Plus;
            platforms = platforms.linux;
        };
    }
