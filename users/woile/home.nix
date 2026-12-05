# Use this with Home Manager only
{
  pkgs,
  ...
}:
{

  home.username = "woile";
  home.homeDirectory = "/home/woile";

  # This value determines the Home Manager release that your
  # configuration is compatible with. This helps avoid breakage
  # when a new Home Manager release introduces backwards
  # incompatible changes.
  #
  # You can update Home Manager without changing this value. See
  # the Home Manager release notes for a list of state version
  # changes in each release.
  home.stateVersion = "26.11";

  # disable home-manager news
  news.display = "silent";

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;
  programs.direnv = {
    enable = true;
    config.global = {
      # Make direnv messages less verbose
      hide_env_diff = true;
    };
  };
  programs.bash.enable = true;
  programs.git = {
    enable = true;
    signing = {
      format = "ssh";
      signByDefault = true;
      key = "~/.ssh/santiwilly+git@gmail.com.pub";
    };
    settings = {
      user.email = "santiwilly@gmail.com";
      user.name = "Santiago Fraire Willemoes";
      init.defaultBranch = "main";
    };
    includes = [
      {
        path = "~/projects/kpn/.gitconfig";
        condition = "gitdir:~/projects/kpn/";
      }
    ];
  };
  programs.eza = {
    enable = true;
    icons = "auto";
    enableNushellIntegration = true;
  };
  programs.bat = {
    enable = true;
  };
  programs.gpg.enable = true;
  programs.gpg.publicKeys = [
    {
      source = ../../security/gpg-pubkeys.txt;
      trust = 5;
    }
  ];
  # network diagnostics
  programs.trippy.enable = false;

  programs.firefox = {
    enable = true;

    nativeMessagingHosts = [
      pkgs.firefoxpwa
      pkgs.kdePackages.plasma-browser-integration
    ];

    policies.ExtensionSettings = {
      # Spanish (Spain) Dictionary
      "es-AR@dictionaries.addons.mozilla.org" = {
        install_url = "https://addons.mozilla.org/firefox/downloads/latest/diccionario-espa%C3%B1ol-argentina/latest.xpi";
        installation_mode = "force_installed";
      };
      # Dutch Dictionary
      "nl-NL@dictionaries.addons.mozilla.org" = {
        install_url = "https://addons.mozilla.org/firefox/downloads/latest/woordenboek-nederlands/latest.xpi";
        installation_mode = "force_installed";
      };
      # Portuguese (Portugal) Dictionary
      "pt-PT@dictionaries.addons.mozilla.org" = {
        install_url = "https://addons.mozilla.org/firefox/downloads/latest/european-portuguese-spellcheck/latest.xpi";
        installation_mode = "force_installed";
      };
    };

    profiles.default = {
      id = 0;
      name = "default";
      isDefault = true;
      settings = {
        # Enable WebGPU core API
        "dom.webgpu.enabled" = true;
        "gfx.webrender.all" = true;
      };
    };
  };

  programs.wezterm = {
    enable = true;
  };
  programs.nushell = {
    enable = true;
  };
  programs.fd = {
    enable = true;
  };
  programs.helix = {
    enable = true;
    defaultEditor = true;
  };
  # nix helper, replacement for nixos and home-manager
  programs.nh = {
    enable = true;
  };
  programs.uv = {
    enable = true;
    settings = {
      python-downloads = "never";
      python-preference = "only-system";
    };
  };
  programs.librewolf = {
    enable = true;
    languagePacks = [
      "en-GB"
      "es-AR"
      "pt-PT"
      "nl"
    ];
    nativeMessagingHosts = [
      pkgs.firefoxpwa
      pkgs.kdePackages.plasma-browser-integration
    ];
  };

  home.packages = with pkgs; [
    # custom coreutils
    just # make alternative
    macchina # neofetch alternative
    d2 # diagrams
    dust # du replacement
    dysk

    btop
    bottom

    unrar-free

    # network
    dig # dns lookup tool
    netscanner # network diagnostics

    # TUI
    gitui # tig alternative
    bluetui

    # python development
    python312

    # security
    gpg-tui
    rage # age encryption
    gopass
    gopass-jsonapi
    openssl

    # AI
    # mistral-vibe
    opencode

    # GUI
    obsidian
    telegram-desktop
    transmission_4-qt
    signal-desktop
    vlc
    digital
    # stremio

    # rustdesk-flutter

    onlyoffice-desktopeditors
    # ventoy-full-gtk  # marked insecure as of now

    # nix tooling
    nixfmt
    nixd
    nil

    nss

    #others
    firefoxpwa
    slint-lsp
  ];

  home.shellAliases = {
    ls = "exa -l";
    neofetch = "macchina";
    tig = "gitui";
    cat = "bat -pp";
    du = "dust";
    htop = "btm";

  };

  services.gpg-agent = {
    enable = true;
    enableBashIntegration = true;
    enableSshSupport = true;
    pinentry.package = pkgs.pinentry-qt;
    defaultCacheTtlSsh = 8 * 60 * 60; # 8 hours
    maxCacheTtlSsh = 8 * 60 * 60; # 8 hours
  };

  services.kdeconnect.enable = true;
}
