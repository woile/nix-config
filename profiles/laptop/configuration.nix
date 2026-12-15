{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    #  vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
    #  wget
    usbutils
    # clipboard
    wl-clipboard-rs
    # used to sign PDF by okular
    nss_latest

    ripgrep
    # TUI
    systemctl-tui
  ];

  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  programs.nix-ld = {
    enable = true;
  };

  programs.partition-manager.enable = true;

  programs.bandwhich.enable = true;
  programs.captive-browser.enable = true;
  programs.captive-browser.interface = "wlp99s0";
  programs.starship.enable = true;

  # automatic timezone, DISABLED: DIGI IP point to Romania
  services.automatic-timezoned.enable = false;
  services.geoclue2.geoProviderUrl = "https://api.beacondb.net/v1/geolocate";

  # Enable CUPS to print documents.
  services.printing.enable = true;
  services.printing.cups-pdf.enable = true;
  services.printing.cups-pdf.instances = {
    pdf = {
      settings = {
        Out = "\${HOME}/pdf-printed";
        UserUMask = "0033";
      };
    };
  };

  # mDNS (service discovery on a local network)
  services.avahi = {
    enable = true;
    # Provide info to the Name Service Switch (NSS) of the host about the local network
    nssmdns4 = true;
    nssmdns6 = true;
    openFirewall = true;
    settings = {
      server = {
        allow-point-to-point = true;
      };
      publish = {
        disable-publishing = false;
        disable-user-service-publishing = false;
        publish-addresses = true;
        publish-workstation = true;
        publish-hinfo = true;
      };
    };
  };

  # disable pulseaudio
  services.pulseaudio.enable = false;
  # Enable sound with pipewire.
  security.rtkit.enable = true; # for performance
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;
    # If you want to use JACK applications, uncomment this
    #jack.enable = true;

    # use the example session manager (no others are packaged yet so this is enabled by default,
    # no need to redefine it in your config for now)
    #media-session.enable = true;
  };
  # Enable the OpenSSH daemon.
  services.openssh.enable = true;
  services.rsyncd.enable = true;
  services.flatpak.enable = true;

  fonts = {
    fontconfig = {
      enable = true;
      defaultFonts = {
        serif = [ "Noto Serif" ];
        sansSerif = [ "Noto Sans" ];
        monospace = [ "Noto Sans Mono" ];
        emoji = [ "Noto Color Emoji" ];
      };
    };
    packages = with pkgs; [
      # defaults
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      noto-fonts-color-emoji

      # more fonts
      nerd-fonts.iosevka
      nerd-fonts.jetbrains-mono
      iosevka
    ];
  };

  # Open ports in the firewall.
  networking.firewall = {
    allowedTCPPorts = [
      51413 # transmission
      5900 # SPICE
      21118 # RustDesk
      8080 # local
    ];
  };
  networking.nameservers = [
    "86.54.11.1"
    "2a13:1001::86:54:11:1"
    "1.1.1.1"
  ];

  virtualisation = {
    containers.enable = true;

    podman = {
      enable = true;
      dockerCompat = true;
      defaultNetwork.settings.dns_enabled = true; # Required for containers under podman-compose to be able to talk to each other.
    };

    docker = {
      # Consider disabling the system wide Docker daemon
      enable = false;

      rootless = {
        enable = false;
        setSocketVariable = true;
        # Optionally customize rootless Docker daemon settings
        daemon.settings = {
          dns = [
            "86.54.11.1"
            "1.1.1.1"
          ];
        };
      };
    };
  };

  nix = {
    # Store optimization
    optimise = {
      automatic = true;
      dates = [ "13:00" ];
    };

    # Garbage collection
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 7d";
    };

    settings = {
      trusted-users = [ "@wheel" ];

      experimental-features = [
        "nix-command"
        "flakes"
      ];
      substituters = [
        "https://cache.nixos.org/"
        "https://nix-community.cachix.org"
        "https://reciperium.cachix.org"
        "https://woile.cachix.org"
      ];
      trusted-public-keys = [
        "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        "reciperium.cachix.org-1:xAmT5McauMNqMlXkkyVzDzoDNO6G+Zo7gCAUYaPsGxQ="
        "woile.cachix.org-1:i67QD9uyZmig2S6qZ+r+ADyboWjbTyWn3DBmBYKJk+E="
      ];
    };
  };

  # nixpkgs instance config
  nixpkgs = {
    config = {
      # Always allow unfree packages
      allowUnfree = true;
      # Workaround for https://github.com/nix-community/home-manager/issues/2942
      allowUnfreePredicate = _: true;
    };
  };
  nixpkgs.config.permittedInsecurePackages = [
    "librewolf-unwrapped-151.0.2-1"
    "librewolf-151.0.2-1"
    "electron-39.8.10"
  ];
}
