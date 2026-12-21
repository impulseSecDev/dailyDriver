###############################################################################
# Configuration.nix
###############################################################################

{ config, pkgs, lib, ... }:

{
  imports =
    [ # Include the results of the hardware scan.
      ./user.nix
      ./networking.nix
      ./virtualization.nix
      ./environment.nix
      ./services.nix
      ./programs.nix
      ./wireguard.nix
      ./fluent-bit.nix
      ./wazuh-agent.nix
      ./ai.nix
      ./nginx.nix
      ./neovim.nix
    ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.supportedFilesystems = lib.mkForce [ "vfat" "fat32" "exfat" "ext4" "btrfs" ];

  boot.lanzaboote = {
    enable = true;
    pkiBundle = "/var/lib/sbctl";
    autoGenerateKeys.enable = true;
    autoEnrollKeys = {
      enable = true;
      # Automatically reboot to enroll the keys in the firmware
      autoReboot = true;
    };
  };
  
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
  };

  boot.initrd.luks.devices."cryptdata" = {
    device = "/dev/disk/by-uuid/d83ed681-7a97-4689-8c15-8a8a94fcdc37";
    allowDiscards = true;
    crypttabExtraOpts = [ "tpm2-device=auto" ];
  };


  boot.kernelPackages = pkgs.linuxPackages;

  # Extra Kernel Modules - v4l2loopback
  boot.extraModulePackages = with config.boot.kernelPackages; [
    v4l2loopback
  ];
  boot.initrd.kernelModules = [ "amdgpu" ];
  # no longer any effect on unstable channel boot.initrd.systemd.enable = true;
  hardware.amdgpu.initrd.enable = true;
  hardware.enableRedistributableFirmware = true;


  boot.kernelParams = lib.mkForce [
    "amdgpu.ppfeaturemask=0xffffffff"
    "usbcore.autosuspend=-1"
  ];

  swapDevices = [{
    device = "/var/lib/swapfile";
    size = 8 * 1024;
  }];

  services.fstrim = {
    enable = true;
    interval = "weekly";
  };

  networking.hostName = "PlayWasHere"; # Define your hostname.
  networking.networkmanager.enable = true;  # Easiest to use and most distros use this by default.

  # Set your time zone.
  time.timeZone = "America/Detroit";
  services.ntp.enable = true;

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";
  console = {
    font = "Lat2-Terminus16";
    #keyMap = "us";
    useXkbConfig = true; # use xkbOptions in tty.
  };

  boot.blacklistedKernelModules = [ "nvidia" ];

  boot.kernelModules = [
    "v4l2loopback"
  ];

  # Improve memory performance for games & Windows applications using Wine/Proton
  boot.kernel.sysctl = {
    "vm.max_map_count" = 2147483642;
  };


  boot.extraModprobeConfig = ''
    options v4l2loopback devices=1 video_nr=1 card_label="OBS Cam" exclusive_caps=1
  '';

  security.polkit.enable = true;

  # Enable the X11 windowing system.
  services.xserver.enable = true;

  services.xserver.videoDrivers = [ "amdgpu" ];

  hardware.graphics = {
    enable = true; # Enable Vulkan and GPU support
    enable32Bit = true;
  };

  hardware.amdgpu.overdrive.enable = true; #enable OC with AMD
  hardware.amdgpu.opencl.enable = true; 

  # Configure keymap in X11
  services.xserver.xkb.layout = "us";
  # services.xserver.xkbOptions = "eurosign:e,caps:escape";

#Enabled for via
  hardware.keyboard.qmk.enable = true;
  services.udev.packages = with pkgs; [ 
    qmk
    qmk-udev-rules # the only relevant
    qmk_hid
    via
    vial
  ];
  # services.udev.extraRules = ''
  #   KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{serial}=="*vial:f64c2b3c*", ATTRS{idVendor}=="320f", ATTRS{idProduct}=="5044", MODE="0660", GROUP="users", TAG+="uaccess", TAG+="udev-acl" 
  # '';

  # Enable sound and Pipewire
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    extraConfig = {
      pipewire-pulse = {
        pulse.min.quantum = "1024/48000";
      };
    };

    #vr audio fix
    wireplumber.extraConfig."99-alsa-period-size-rules" = {
      "monitor.alsa.rules" = [
        {
          matches = [
            # This matches the value of the 'node.name' property of the node.
            {
              "node.name" = "~alsa_output.*";
            }
          ];
          actions = {
            # Apply all the desired node specific settings here.
            "update-props" = {
              "api.alsa.period-size" = 1024;
              "api.alsa.headroom" = 8192;
            };
          };
        }
      ];  
    };
  };  

  # services.jack = {
  #   jackd.enable = true;
  #   alsa.enable = false;
  #   loopback.enable = true;
  # };

  # Disable root password
  users.users.root.hashedPassword = "!";

  # System packages
  environment.systemPackages = with pkgs; [
    wget
    pavucontrol
    networkmanagerapplet
    btop-rocm
    gitFull
    usbutils
    coreutils-full
    udiskie
    zip
    unzip
    bat
    eza
    playerctl
    nix-index
    busybox
    lxqt.lxqt-policykit
    polkit_gnome
    cloudflared
    sops
    zeek
    foot
    via
    qmk
    qmk-udev-rules
    tpm2-tss
  ];

  nixpkgs.config.permittedInsecurePackages = [
    "electron-39.8.10"
    "qutebrowser-3.7.0"
  ];

  nixpkgs.config.allowUnfree = true;

  # Fonts
  fonts = {
    fontconfig.enable = true; # prevents font cache corruption
    packages = with pkgs; [
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
      liberation_ttf
      fira
      nerd-fonts.zed-mono
      nerd-fonts.ubuntu-sans
      nerd-fonts.ubuntu-mono
      nerd-fonts.hack
      nerd-fonts.victor-mono
      nerd-fonts.jetbrains-mono
      dejavu_fonts #required for bottles
    ];
  };

  # Uncomment if Bluetooth needed
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
  };

  services.blueman.enable = true;

  fonts.fontDir.enable = true;

  nix.settings.auto-optimise-store = true;

  sops = {
    defaultSopsFile = ./secrets/secrets.yaml;
    age.keyFile = "/var/lib/sops-nix/keys.txt";
  };  

  environment = {
    shellAliases = {
      sops-edit = "sudo SOPS_AGE_KEY_FILE=/var/lib/sops-nix/keys.txt sops";
      vi = "nvim";
      vim = "nvim";
    };
    variables = {
      EDITOR = "nvim";
      SUDO_EDITOR = "nvim";
      VISUAL = "nvim";
      SOPS_EDITOR = "vim";
    };  
  };

  nix.settings.trusted-users = [ "root" "tim" ];
  
  # Preserve installation stateVersion comments
  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It's perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "26.05"; # Did you read the comment?
}


