{pkgs}: let
    ocrTesseract = pkgs.tesseract.override {
        enableLanguages = ["eng"];
    };
in
    (pkgs.mkShell.override {stdenv = pkgs.clangStdenv;}) {
        nativeBuildInputs = with pkgs; [
            qt6.wrapQtAppsHook
            cmake
            ninja
        ];

        buildInputs = with pkgs; [
            qt6.qtbase
            qt6.qtdeclarative
            qt6.qtmultimedia
            ddcutil
            pipewire.dev
            ocrTesseract
            leptonica
            wayland
            mold
        ];

    packages = with pkgs; [
            go
            gopls
            golangci-lint
            nil
            pkg-config
            wayland-scanner
            qt6.qttools
            qt6.qtshadertools
            python314Packages.pillow
            python314Packages.materialyoucolor
            harfbuzz.dev
            dbus
            clang
            clazy
            clang-tools
            gdb
        ];

    shellHook = ''
            FLAGS='--glsl "450,330,300 es" --hlsl 50 --msl 12'
            FRAG_ONLY_FLAGS='--glsl "150,330,300 es" --hlsl 50 --msl 12'

            compile_if_missing() {
                local output="$1"
                local input="$2"
                local flags="''${3:-$FLAGS}"

                if [ ! -f "$output" ]; then
                    echo "Compiling: $output"
                    eval qsb $flags -o "$output" "$input"
                fi
            }
            for src in Assets/shaders/transitions/*.frag Assets/shaders/*.frag; do
                [ -e "$src" ] || continue
                compile_if_missing "''${src}.qsb" "$src" "$FRAG_ONLY_FLAGS"
            done
            export TESSDATA_PREFIX="''${TESSDATA_PREFIX:-${ocrTesseract}/share/tessdata}"
            echo "vast-shell environment (clang toolchain)"
        '';
}
