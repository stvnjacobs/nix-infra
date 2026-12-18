{ config, pkgs, lib, ... }:
{
  home.packages = [
    pkgs.hurl
    pkgs.bat
    pkgs.shellcheck
    pkgs.duckdb
    pkgs.obsidian
    pkgs.unstable.opencode
    pkgs.unstable.jujutsu
    pkgs.unstable.xan
    pkgs.unstable.zed-editor
    pkgs.unstable.zmx
    pkgs.discord
    pkgs.slack
    # Developer Edition doesn't read the system Firefox policies, so the
    # portal file picker has to be set on this package too.
    (pkgs.firefox-devedition.override {
      extraPrefs = ''
        lockPref("widget.use-xdg-desktop-portal.file-picker", 1);
      '';
    })
    pkgs.patched.ladybird
    pkgs.gh
    pkgs.flakes.tg
    pkgs.linode-cli
    pkgs.unstable.awscli2
    pkgs.ledger-live-desktop
    pkgs.yt-dlp
    pkgs.exiftool
    pkgs.gimp
    pkgs.inkscape
    pkgs.krita
    pkgs.pinta
    pkgs.audacity
    pkgs.mpv
    pkgs.vlc
    pkgs.feh
    pkgs.playerctl
    pkgs.pavucontrol
    pkgs.gcc
    pkgs.python3

    pkgs.gopls

    pkgs.nixfmt

    # fonts
    pkgs.dejavu_fonts

    # sway
    pkgs.grim # screenshot functionality
    pkgs.slurp # screenshot functionality
    pkgs.wl-clipboard # wl-copy and wl-paste for copy/paste from stdin / stdout
    pkgs.mako # notification system developed by swaywm maintainer
    pkgs.kanshi
    pkgs.sway-contrib.grimshot
    pkgs.wdisplays
    pkgs.swappy
  ];

  fonts.fontconfig.enable = true;

  xdg.mimeApps = {
    enable = true;
    defaultApplications =
      let
        browser = "org.ladybird.Ladybird.desktop";
      in
      {
        "text/html" = browser;
        "application/xhtml+xml" = browser;
        "x-scheme-handler/http" = browser;
        "x-scheme-handler/https" = browser;
        "application/pdf" = "firefox-devedition.desktop";
        "x-scheme-handler/slack" = "slack.desktop";
        "x-scheme-handler/claude-cli" = "claude-code-url-handler.desktop";
      };
  };

  # `nas` is the Tailscale name, so the share mounts at home and away.
  xdg.configFile."gtk-3.0/bookmarks" = {
    text = ''
      file://${config.home.homeDirectory}/Documents
      file://${config.home.homeDirectory}/Music
      file://${config.home.homeDirectory}/Pictures
      file://${config.home.homeDirectory}/Videos
      file://${config.home.homeDirectory}/Downloads
      smb://nas/home/ NAS home
    '';
  };

  editorconfig = {
    enable = true;
    settings = {
      "*" = {
        charset = "utf-8";
        end_of_line = "lf";
        insert_final_newline = true;
      };
    };
  };

  services.rex = {
    enable = true;
    tailscale.enable = true;
  };

  programs = {
    ssh = {
      enable = true;
      enableDefaultConfig = false;
    };
    gpg.enable = true;
    fuzzel.enable = true;
    bat.enable = true;
    tangled.enable = true;

    claude-code = {
      enable = true;
      package = pkgs.unstable.claude-code;
      mcpServers.tangled.command = "${pkgs.flakes.tgmcp}/bin/tgmcp";
      # TODO: drop claude's unset-ld-library-path plugin (NixOS/nixpkgs#584726).
      # The nixpkgs wrapper puts alsa-lib on LD_LIBRARY_PATH for voice mode,
      # and every command Claude runs inherits it. Programs from an older
      # nixpkgs then load that libasound and fail on its newer glibc. The
      # plugin can go once `pkgs.unstable.claude-code`'s bin/claude no longer
      # sets LD_LIBRARY_PATH. That PR waits on the patchelf 0.19.3 update in
      # NixOS/nixpkgs#582116.
      plugins.unset-ld-library-path =
        pkgs.linkFarm "claude-unset-ld-library-path" {
          ".claude-plugin/plugin.json" = pkgs.writeText "plugin.json" (
            builtins.toJSON { name = "unset-ld-library-path"; }
          );
          "hooks/hooks.json" = pkgs.writeText "hooks.json" (
            builtins.toJSON {
              hooks.SessionStart = [
                {
                  hooks = [
                    {
                      type = "command";
                      command = toString (
                        pkgs.writeShellScript "unset-ld-library-path" ''
                          echo 'unset LD_LIBRARY_PATH' >> "$CLAUDE_ENV_FILE"
                        ''
                      );
                    }
                  ];
                }
              ];
            }
          );
        };
    };

    # Settings from https://github.com/mrzool/bash-sensible
    bash = {
      enable = true;

      historySize = 500000;
      historyFileSize = 100000;
      historyControl = [ "erasedups" "ignoreboth" ];
      historyIgnore = [ "&" "[ ]*" "exit" "ls" "bg" "fg" "history" "clear" ];

      shellOptions = [
        "checkwinsize"
        "globstar"
        "histappend"
        "cmdhist"
        "autocd"
        "dirspell"
        "cdspell"
        "cdable_vars"
      ];

      initExtra = ''
        set -o noclobber
        PROMPT_DIRTRIM=2
        HISTTIMEFORMAT='%F %T '

        # Append to PROMPT_COMMAND to avoid clobbering ghostty's integration
        PROMPT_COMMAND="''${PROMPT_COMMAND:+$PROMPT_COMMAND; }history -a"

        bind Space:magic-space
        bind "set completion-ignore-case on"
        bind "set completion-map-case on"
        bind "set show-all-if-ambiguous on"
        bind "set mark-symlinked-directories on"

        bind '"\e[A": history-search-backward'
        bind '"\e[B": history-search-forward'
        bind '"\e[C": forward-char'
        bind '"\e[D": backward-char'
      '';
    };

    ghostty = {
      enable = true;
      enableBashIntegration = true;
      installBatSyntax = true;
      installVimSyntax = true;
      settings = {
        font-size = 8;
        keybind = [
          "ctrl+h=goto_split:left"
          "ctrl+l=goto_split:right"
        ];
      };
    };

    git = {
      enable = true;
      lfs.enable = true;
      settings = {
        user = {
          name = "Steven Jacobs";
          email = "stjacobs@fastmail.fm";
        };
        init.defaultBranch = "main";
        github.user = "stvnjacobs";
        gitlab.user = "stvnjacobs";
      };
    };

    emacs = {
      enable = true;
      package = pkgs.emacs-gtk;
      extraConfig = ''
        (setq standard-indent 2)
      '';
    };

    # TODO: set up mail accounts in Home Manager.
    # inspiration: https://github.com/averyanalex/dotfiles/blob/main/profiles/mail.nix
    thunderbird = {
      enable = true;
      profiles = {
        default = {
          isDefault = true;
        };
      };
    };

    aerc = {
      enable = true;
      extraConfig = {};
    };

    tmux = {
      enable = true;
      clock24 = true;
      keyMode = "vi";
    };

    direnv = {
      enable = true;
      enableBashIntegration = true;
      nix-direnv.enable = true;
    };

    go = {
      enable = true;
      env = {
        GOPATH = "$HOME/code/go";
      };
    };
    swaylock = {
      enable = true;
      settings.color = "4B5C43";
    };
  };

  services = {
    gpg-agent.enable = true;
    emacs.enable = true;
    syncthing.enable = true;
    keybase.enable = true;
    swayidle =
      let
        lock = "${config.programs.swaylock.package}/bin/swaylock -f";
        swaymsg = "${config.wayland.windowManager.sway.package}/bin/swaymsg";
      in
      {
        enable = true;
        systemdTargets = [ "sway-session.target" ];
        timeouts = [
          {
            timeout = 300;
            command = lock;
          }
          {
            timeout = 360;
            command = "${swaymsg} 'output * power off'";
            resumeCommand = "${swaymsg} 'output * power on'";
          }
        ];
        events = {
          before-sleep = lock;
          lock = lock;
        };
      };
    kanshi = {
      enable = true;
      systemdTarget = "sway-session.target";
      settings = [
        {
          profile.outputs = [
            {
              criteria = "eDP-1";
              mode = "2256x1504@60";
              position = "0,0";
              status = "enable";
              scale = 1.8;
            }
          ];
        }

        {
          profile.outputs = [
            {
              criteria = "Dell Inc. DELL U2723QE 7W4SXN3";
              mode = "3840x2160@60";
              position = "0,0";
              status = "enable";
              scale = 1.5;
            }
            {
              criteria = "eDP-1";
              mode = "2256x1504@60";
              position = "2560,0";
              status = "enable";
              scale = 1.8;
            }
          ];
        }
      ];
    };
  };

  # reference - https://github.com/shaunsingh/nix-darwin-dotfiles/blob/631f4c9b5e6d2000a127a8f75ef461bfd9794b5a/sway/home.nix
  wayland.windowManager.sway = {
    enable = true;
    config = rec {
      modifier = "Mod4";
      menu = "${pkgs.fuzzel}/bin/fuzzel";
      terminal = "${config.programs.ghostty.package}/bin/ghostty";
      startup = [
        # Launch Firefox on start
        #{command = "firefox";}

        # A sway reload resets outputs to the sway config, and kanshi only
        # reapplies its profile when outputs are plugged in or removed.
        {
          command = "${config.services.kanshi.package}/bin/kanshictl reload";
          always = true;
        }
      ];
      defaultWorkspace = "workspace number 1";
      input = {
        "keyboard" = {
          xkb_layout = "us";
        };
        "type:touchpad" = {
          tap = "disabled";
          natural_scroll = "enabled";
          accel_profile = "adaptive";
          click_method = "clickfinger";
          clickfinger_button_map = "lrm";
        };
      };
      output = {
        "*" = {
          background = "#4B5C43 solid_color";
        };
      };
      focus = {
        followMouse = "no";
      };
      #gaps = { };
      keybindings = lib.mkOptionDefault {
        "XF86MonBrightnessDown" = "exec brightnessctl set 5%-";
        "XF86MonBrightnessUp" = "exec brightnessctl set 5%+";
        "XF86AudioRaiseVolume" = "exec pactl set-sink-volume @DEFAULT_SINK@ +5%";
        "XF86AudioLowerVolume" = "exec pactl set-sink-volume @DEFAULT_SINK@ -5%";
        "XF86AudioMute" = "exec pactl set-sink-mute @DEFAULT_SINK@ toggle";
        "XF86AudioPlay" = "exec playerctl play-pause";
        "XF86AudioNext" = "exec playerctl next";
        "XF86AudioPrev" = "exec playerctl previous";
        # Screenshots:
        # Super+P: Current window
        # Super+Shift+p: Select area
        # Super+Alt+p Current output
        # Super+Ctrl+p Select a window
        "Mod4+p" = "exec ${pkgs.sway-contrib.grimshot}/bin/grimshot save active";
        "Mod4+Shift+p" = "exec ${pkgs.sway-contrib.grimshot}/bin/grimshot save area";
        "Mod4+Mod1+p" = "exec ${pkgs.sway-contrib.grimshot}/bin/grimshot save output";
        "Mod4+Ctrl+p" = "exec ${pkgs.sway-contrib.grimshot}/bin/grimshot save window";
        "Mod4+Escape" = "exec loginctl lock-session";
      };
    };
    systemd.enable = true;
  };

  # Bound to sway rather than graphical-session.target because full desktops
  # such as GNOME run their own polkit agent, and only one can serve a session.
  systemd.user.services.soteria = {
    Unit = {
      Description = "Soteria polkit authentication agent";
      PartOf = [ "sway-session.target" ];
      After = [ "sway-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.soteria}/bin/soteria";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "sway-session.target" ];
  };

  # sudo and the polkit dialog show nothing on screen while fprintd waits
  # for a finger.
  systemd.user.services.fingerprint-notify = {
    Unit = {
      Description = "Notify when the fingerprint reader is waiting";
      PartOf = [ "sway-session.target" ];
      After = [ "sway-session.target" ];
    };
    Service = {
      ExecStart = lib.getExe (pkgs.writeShellApplication {
        name = "fingerprint-notify";
        runtimeInputs = [ pkgs.glib pkgs.gnused ];
        text = builtins.readFile ../../scripts/fingerprint-notify.sh;
      });
      # Hands the power button light back to the embedded controller if the
      # notifier stops while it holds the light.
      ExecStopPost = "${pkgs.runtimeShell} -c 'echo chromeos-auto > /sys/class/leds/chromeos:multicolor:power/trigger || true'";
      Restart = "always";
    };
    Install.WantedBy = [ "sway-session.target" ];
  };

  systemd.user.services.immich-stack-raw-jpg = {
    Unit.Description = "Stack the JPG and RAW files of new shots in Immich";
    Service = {
      Type = "oneshot";
      ExecStart = lib.getExe (pkgs.writeShellApplication {
        name = "immich-stack-raw-jpg";
        runtimeInputs = [ pkgs.python3 pkgs.exiftool ];
        text = ''
          IMMICH_API_KEY=$(< "$HOME/.config/immich/api-key")
          export IMMICH_API_KEY
          exec python3 -I ${../../scripts/immich-stack-raw-jpg.py} --apply
        '';
      });
    };
  };

  # Immich scans the NAS library at midnight. The script only needs the new
  # assets to exist, not to be processed, so this leaves plenty of margin.
  systemd.user.timers.immich-stack-raw-jpg = {
    Unit.Description = "Stack new shots in Immich nightly";
    Timer = {
      OnCalendar = "*-*-* 03:00:00";
      # The laptop may be off or asleep at 3am.
      Persistent = true;
    };
    Install.WantedBy = [ "timers.target" ];
  };

  dconf.settings = {
    "org/virt-manager/virt-manager/connections" = {
      autoconnect = [ "qemu:///system" ];
      uris = [ "qemu:///system" ];
    };
  };

  # The state version is required and should stay at the version you
  # originally installed.
  home.stateVersion = "24.11";
}
