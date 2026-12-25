{self}: {
    config,
    lib,
    pkgs,
    ...
}: let
    cfg = config.programs.quickshell-shell;

    compositorName = lib.getName cfg.greetd.compositorPackage;
    compositorVersion = lib.getVersion cfg.greetd.compositorPackage;
    isLegacyHyprland = compositorVersion != "" && lib.versionOlder compositorVersion "0.55";

    greeterLauncher = pkgs.writeShellScript "vast-greeter-launch" ''
        export PATH="${cfg.greetd.compositorPackage}/bin:${cfg.package}/bin:$PATH"
        export VAST_QUICKSHELL_BIN="${cfg.package}/bin/quickshell"
        export VAST_GREETER_QML="${cfg.package}/share/quickshell/Qml/greeter.qml"
        ${lib.optionalString (cfg.greetd.exitCommand != null) ''
            export VAST_GREETER_EXIT_CMD=${lib.escapeShellArg cfg.greetd.exitCommand}
        ''}
        exec "${cfg.package}/share/quickshell/Assets/shell/greeter-launch.sh"
    '';

    greeterConfig =
        if lib.hasPrefix "mango" compositorName
        then
            pkgs.writeText "mango-greeter.conf" ''
                animations=0
                layer_animations=0
                root_color=0x000000ff
                ${cfg.greetd.extraConfig}
                exec_once=${greeterLauncher}
            ''
        else if lib.hasPrefix "sway" compositorName
        then
            pkgs.writeText "sway-greeter.conf" ''
                output * bg #000000 solid_color
                ${cfg.greetd.extraConfig}
                exec ${greeterLauncher}
            ''
        else if lib.hasPrefix "hyprland" compositorName && isLegacyHyprland
        then
            pkgs.writeText "hyprland-greeter.lua" ''
                hl.config {
                    animations = {
                        enabled = false
                    },

                    misc = {
                        disable_hyprland_logo = true
                        disable_splash_rendering = true
                        background_color = 0x1e1e2e,
                    },
                }
                ${cfg.greetd.extraConfig}
                exec-once = ${greeterLauncher}
            ''
        else if lib.hasPrefix "hyprland" compositorName
        then
            pkgs.writeText "hyprland-greeter.lua" ''
                hl.config({
                    animations = {
                        enabled = false,
                    },
                    misc = {
                        disable_hyprland_logo = true,
                        disable_splash_rendering = true,
                        background_color = 0x000000,
                    },
                })
                ${cfg.greetd.extraConfig}
                hl.on("hyprland.start", function()
                    hl.exec_cmd(${builtins.toJSON "${greeterLauncher}"})
                end)
            ''
        else if lib.hasPrefix "niri" compositorName
        then
            pkgs.writeText "niri-greeter.kdl" ''
                animations {
                    off
                }
                layout {
                    background-color "#000000"
                }
                ${cfg.greetd.extraConfig}
                spawn-at-startup "${greeterLauncher}"
            ''
        else
            pkgs.writeText "greeter.conf" ''
                ${cfg.greetd.extraConfig}
                exec=${greeterLauncher}
            '';

    defaultGreeterCommand =
        if lib.hasPrefix "river" compositorName
        then "${lib.getExe cfg.greetd.compositorPackage} -c ${greeterLauncher}"
        else if lib.hasPrefix "labwc" compositorName
        then "${lib.getExe cfg.greetd.compositorPackage} -S ${greeterLauncher}"
        else "${lib.getExe cfg.greetd.compositorPackage} -c ${greeterConfig}";

    customOcrTessdata =
        if cfg.ocrLanguages != null
        then "${pkgs.tesseract.override {enableLanguages = cfg.ocrLanguages;}}/share/tessdata"
        else null;

    autoDetectedVpnUnits =
        map (name: "wg-quick-${name}.service") (builtins.attrNames (config.networking.wg-quick.interfaces or {}))
        ++ map (name: "wireguard-${name}.service") (builtins.attrNames (config.networking.wireguard.interfaces or {}))
        ++ map (name: "openvpn-${name}.service") (builtins.attrNames (config.services.openvpn.servers or {}));

    effectiveManagedVpnUnits =
        if cfg.vpn.managedSystemdUnits != []
        then cfg.vpn.managedSystemdUnits
        else autoDetectedVpnUnits;

    vpnManagedUnitsFile = pkgs.writeText "vast-vpn-managed-units" (
        lib.concatStringsSep "\n" effectiveManagedVpnUnits + "\n"
    );
in {
    options.programs.quickshell-shell = {
        enable = lib.mkEnableOption "quickshell shell";

        systemd = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Start vast-shell with systemd-services";
        };

        package = lib.mkOption {
            type = lib.types.package;
            default = self.packages.${pkgs.system}.default;
            description = "The quickshell-shell package to use";
        };

        installFonts = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Install required fonts (recommended)";
        };

        extraPackages = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [];
            description = "Extra packages to make available to quickshell";
        };

        ocrLanguages = lib.mkOption {
            type = lib.types.nullOr (lib.types.listOf lib.types.str);
            default = null;
            description = ''
                Optional list of Tesseract OCR language codes (for example ["eng" "ind" "jpn"])
                to expose via TESSDATA_PREFIX. When null, vast-shell uses its bundled default ("eng")
                plus any languages downloaded on demand in Settings.
            '';
        };

        greetd = {
            enable = lib.mkEnableOption "greetd login manager with the quickshell greeter";

            user = lib.mkOption {
                type = lib.types.str;
                default = "greeter";
                description = "The user to run the greeter session";
            };

            restart = lib.mkOption {
                type = lib.types.bool;
                default = true;
                description = ''
                    Restart the greeter when it exits. Disable while testing to
                    drop back to a console instead of respawning the greeter.
                '';
            };

            compositorPackage = lib.mkOption {
                type = lib.types.package;
                default = pkgs.mango;
                description = ''
                    The compositor used to run the greeter. Must implement the
                    ext-session-lock-v1 protocol (required by WlSessionLock in
                    the greeter). Note: cage does NOT implement it, so the
                    greeter would run but never display.
                '';
            };

            extraConfig = lib.mkOption {
                type = lib.types.lines;
                default = "";
                description = "Extra lines appended to the greeter compositor config";
            };

            exitCommand = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                description = ''
                    Optional command run after quickshell exits to cleanly close
                    the greeter compositor. When null, greeter-launch.sh
                    auto-detects the running compositor (mango, hyprland, sway,
                    niri, labwc, river) and exits it cleanly.
                '';
            };

            command = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                description = ''
                    Optional override for greetd's default_session.command when
                    using a custom compositor not covered by the built-in presets.
                '';
            };
        };

        pinentry = {
            enable = lib.mkEnableOption "GPG Pinentry (pinentry-vast) integration with vast-shell";

            package = lib.mkOption {
                type = lib.types.package;
                default = self.packages.${pkgs.stdenv.hostPlatform.system}.pinentry-vast;
                description = "The pinentry-vast package providing pinentry-vast and vast-askpass";
            };

            sshAskpass = lib.mkOption {
                type = lib.types.bool;
                default = false;
                description = "Configure SSH_ASKPASS to prompt for SSH passphrases and confirmations via vast-shell";
            };

            sshAskpassRequire = lib.mkOption {
                type = lib.types.enum ["prefer" "force" "never"];
                default = "prefer";
                description = ''
                    Value exported to SSH_ASKPASS_REQUIRE when pinentry.sshAskpass is enabled.
                    Defaults to "prefer" (uses TTY in interactive terminal sessions and vast-shell otherwise).
                    Set to "force" to always prompt via vast-shell even from interactive terminal sessions.
                '';
            };
        };

        vpn = {
            polkitRule = lib.mkEnableOption ''
                Polkit rule allowing unprivileged start/stop/restart of systemd VPN units
                (wg-quick-*.service, wireguard-*.service, openvpn-*.service, warp-svc.service)
                from vast-shell without repeated password prompts
            '';

            polkitGroup = lib.mkOption {
                type = lib.types.str;
                default = "wheel";
                description = "Group allowed to manage systemd VPN units and persistent boot-toggle markers.";
            };

            persistentSystemdToggle = lib.mkEnableOption ''
                Allow persistent boot enable/disable of declarative NixOS WireGuard/OpenVPN
                systemd units from vast-shell using ConditionPathExists marker files in
                /var/lib/vast-vpn/disabled without migrating away from declarative NixOS modules
            '';

            managedSystemdUnits = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                default = [];
                description = ''
                    Optional explicit list of systemd VPN unit names (e.g. ["wg-quick-wg0.service"])
                    to attach ConditionPathExists boot-toggle drop-ins to. When empty and
                    persistentSystemdToggle is enabled, automatically applies to all interfaces in
                    networking.wg-quick.interfaces, networking.wireguard.interfaces, and
                    services.openvpn.servers.
                '';
            };

            tailscaleOperator = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                description = ''
                    Optional username passed to services.tailscale.extraSetFlags as
                    --operator=<user> so Tailscale can be toggled on/off from vast-shell
                    without a Polkit password prompt.
                '';
            };
        };
    };

    config = lib.mkIf cfg.enable {
        environment.systemPackages = [cfg.package] ++ cfg.extraPackages ++ lib.optional cfg.pinentry.enable cfg.pinentry.package;

        programs.gnupg.agent.pinentryPackage = lib.mkIf cfg.pinentry.enable (lib.mkDefault cfg.pinentry.package);

        environment.sessionVariables =
            lib.optionalAttrs (cfg.pinentry.enable && cfg.pinentry.sshAskpass) {
                SSH_ASKPASS = "${cfg.pinentry.package}/bin/vast-askpass";
                SSH_ASKPASS_REQUIRE = cfg.pinentry.sshAskpassRequire;
            }
            // lib.optionalAttrs (customOcrTessdata != null) {
                TESSDATA_PREFIX = customOcrTessdata;
            };

        programs.gpu-screen-recorder.enable = true;

        fonts.packages = lib.optionals cfg.installFonts [
            pkgs.weather-icons
        ];

        systemd.user.services.quickshell-shell = {
            enable = cfg.systemd;
            description = "Shell widget using quickshell";
            after = ["graphical-session.target"];
            partOf = ["graphical-session.target"];
            wantedBy = ["graphical-session.target"];

            serviceConfig = {
                Type = "simple";
                ExecStart = "${cfg.package}/bin/vastctl daemon run";
                Restart = "on-failure";
                RestartSec = "5s";
                Environment =
                    [
                        "WAYLAND_DISPLAY=wayland-1"
                        "XDG_RUNTIME_DIR=/run/user/%U"
                        "QT_QPA_PLATFORM=wayland"
                        "DISPLAY=:0"
                        "PATH=${cfg.package}/bin"
                    ]
                    ++ lib.optional (customOcrTessdata != null) "TESSDATA_PREFIX=${customOcrTessdata}";
            };
        };

        users.groups.i2c = lib.mkIf cfg.greetd.enable {};

        users.users.${cfg.greetd.user} = lib.mkIf cfg.greetd.enable {
            extraGroups = ["input" "video" "i2c"];
        };

        services.greetd = lib.mkIf cfg.greetd.enable {
            enable = true;

            settings.default_session = {
                command =
                    if cfg.greetd.command != null
                    then cfg.greetd.command
                    else defaultGreeterCommand;
                user = cfg.greetd.user;
                inherit (cfg.greetd) restart;
                # source_profile = true;
            };
        };

        security.polkit = lib.mkIf cfg.vpn.polkitRule {
            enable = lib.mkDefault true;
            extraConfig = ''
                polkit.addRule(function(action, subject) {
                    if (action.id == "org.freedesktop.systemd1.manage-units" &&
                        subject.isInGroup(${builtins.toJSON cfg.vpn.polkitGroup})) {
                        var unit = action.lookup("unit");
                        if (/^(wg-quick-.+|wg-quick@.+|wireguard-.+|openvpn-.+|openvpn-client@.+|warp-svc)\.service$/.test(unit)) {
                            return polkit.Result.YES;
                        }
                    }
                });
            '';
        };

        systemd.tmpfiles.rules = lib.mkIf cfg.vpn.persistentSystemdToggle [
            "d /var/lib/vast-vpn 0755 root root -"
            "d /var/lib/vast-vpn/disabled 0775 root ${cfg.vpn.polkitGroup} -"
            "L+ /var/lib/vast-vpn/managed-units - - - - ${vpnManagedUnitsFile}"
        ];

        systemd.services = lib.mkIf cfg.vpn.persistentSystemdToggle (
            lib.listToAttrs (
                map (unit: {
                    name = lib.removeSuffix ".service" unit;
                    value = {
                        unitConfig.ConditionPathExists = "!/var/lib/vast-vpn/disabled/${unit}";
                    };
                })
                effectiveManagedVpnUnits
            )
        );

        services.tailscale.extraSetFlags = lib.mkIf (cfg.vpn.tailscaleOperator != null) [
            "--operator=${cfg.vpn.tailscaleOperator}"
        ];
    };
}
