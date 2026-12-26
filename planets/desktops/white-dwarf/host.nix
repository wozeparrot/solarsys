{
  lib,
  config,
  pkgs,
  inputs,
  ...
}:
let
  customKernel = pkgs.nix-cachyos-kernel.linux-cachyos-latest.override {
    # TODO: re-enable thin LTO once the lld resolve_btfids bug is fixed upstream
    # https://github.com/NixOS/nixpkgs/issues/571232
    lto = "none";
    processorOpt = "zen4";
    bbr3 = true;
  };
  helpers = pkgs.callPackage "${inputs.nix-cachyos-kernel}/helpers.nix" {};

  # ryzen-smu (upstream and our previous override alike) installs its module by
  # hand, which breaks aggregateModules on nixpkgs >= 6bd7526: it expects a
  # kmodigest .ko.cer next to every external module (NixOS/nixpkgs#575192).
  # Install through kbuild's modules_install so the certificate is generated
  # (and the module is compressed like in-tree ones), and build the userspace
  # tool ourselves.
  fixRyzenSmu = kernelPackages:
    kernelPackages.extend (self: super: {
      ryzen-smu = super.ryzen-smu.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace userspace/Makefile --replace-fail "gcc" "cc"
        '';
        postBuild = (old.postBuild or "") + ''
          make -C userspace
        '';
        makeFlags = (old.makeFlags or [ ]) ++ self.kernelModuleMakeFlags ++ [
          "INSTALL_MOD_PATH=${placeholder "out"}"
          "INSTALL_MOD_DIR=kernel/drivers/ryzen_smu"
          "DEPMOD=true"
        ];
        installPhase = null;
        installTargets = [ "modules_install" ];
        installFlags = [
          "-C"
          "${super.kernel.dev}/lib/modules/${super.kernel.modDirVersion}/build"
          "M=$(PWD)"
        ];
        postInstall = (old.postInstall or "") + ''
          install userspace/monitor_cpu -Dm755 -t $out/bin
        '';
      });
    });
  customKernelPackages = fixRyzenSmu (helpers.kernelModuleLLVMOverride (pkgs.linuxKernel.packagesFor customKernel));
in
{
  networking.hostName = "white-dwarf";

  imports = [
    ../common/profiles/graphical.nix
    ../common/profiles/laptop.nix
    ./hardware.nix

    # ../common/profiles/desktops/hikari
    # ../common/profiles/desktops/river
    ../common/profiles/desktops/hyprland

    ../common/profiles/vpn.nix
  ];

  boot.kernelPackages = lib.mkDefault customKernelPackages;

  boot.kernelModules = [
    "v4l2loopback"
    "snd-aloop"
  ];
  boot.extraModulePackages = with config.boot.kernelPackages; [ ryzen-smu ];
  boot.kernelPatches = [ ];
  boot.kernelParams = [
    "amd_pstate=active"
    "psi=1"
    "amd_iommu=off"
  ];
  boot.extraModprobeConfig = ''
    options ttm pages_limit=31457280
    options ttm page_pool_size=15728640
  '';

  specialisation = {
    amdgpu-od.configuration = {
      hardware.amdgpu.overdrive.enable = true;
    };

    latest.configuration = {
      boot.kernelPackages = fixRyzenSmu pkgs.linuxPackages_latest;
      #   boot.kernelPatches = [
      #     {
      #       patch = ./patches/kernel/revert-gtt.patch;
      #       name = "revert-gtt";
      #     }
      #     {
      #       patch = ./patches/kernel/revert-map_bo.patch;
      #       name = "revert-map_bo";
      #     }
      #     {
      #       patch = ./patches/kernel/revert-mtype_uc.patch;
      #       name = "revert-mtype_uc";
      #     }
      #   ];
    };
  };

  hardware.cpu.amd.updateMicrocode = true;

  # nix cross build support
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
  nix.extraOptions = ''
    extra-platforms = aarch64-linux i686-linux
  '';

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      mesa.opencl
      intel-compute-runtime
    ];
  };
  hardware.amdgpu.opencl.enable = true;
  hardware.uinput.enable = true;
  hardware.opentabletdriver.enable = true;
  hardware.enableAllFirmware = true;

  networking.firewall.allowedTCPPorts = [ 29999 ];
  networking.firewall.allowedUDPPorts = [ 29999 ];

  networking.firewall.interfaces.wg-ss = {
    allowedUDPPorts = [ 6504 ];
    allowedTCPPorts = [ 6504 ];
  };

  # ssh only over orion network
  services.openssh = {
    enable = true;
    startWhenNeeded = true;
    openFirewall = false;
  };
  networking.firewall.interfaces.orion-away.allowedTCPPorts = [ 22 ];
  networking.firewall.interfaces.orion-home.allowedTCPPorts = [ 22 ];

  networking.wireless.iwd.settings = {
    General = {
      ControlPortOverNL80211 = false;
    };
  };

  environment.systemPackages = with pkgs; [
    virt-manager
    virt-viewer

    piper

    cifs-utils

    gpu-screen-recorder

    scx.full

    ddcutil
    inotify-tools

    droidcam

    # ss.xencelabs

    android-tools
  ];

  programs.nm-applet.enable = true;
  programs.wireshark = {
    enable = true;
    package = pkgs.wireshark;
  };
  programs.gamemode.enable = true;
  programs.corectrl.enable = true;
  programs.steam = {
    enable = true;
    extest.enable = true;
    extraPackages = with pkgs; [
      hidapi
    ];
  };
  hardware.steam-hardware.enable = true;

  systemd.tmpfiles.rules = [ "f /dev/shm/looking-glass 0660 woze kvm -" ];

  # services.flatpak.enable = true;

  hardware.rtl-sdr.enable = true;

  services.xserver.videoDrivers = [
    "amdgpu"
    "modesetting"
  ];

  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="backlight", KERNEL=="amdgpu_bl1", MODE="0666", RUN+="${pkgs.coreutils}/bin/chmod a+w /sys/class/backlight/%k/brightness"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="03e7", MODE="0666"
    ATTRS{idVendor}=="373b", MODE="0666", GROUP="users"

    # Read write access for all USB3Vision devices
    SUBSYSTEM=="usb", ATTRS{bDeviceClass}=="ef", ATTRS{bDeviceSubClass}=="02", ATTRS{bDeviceProtocol}=="01", ENV{ID_USB_INTERFACES}=="*:ef0500:*", MODE="0666"

    # i2c devices
    SUBSYSTEM=="i2c-dev", GROUP="i2c", MODE="0660"

    # stable gpu symlinks for hyprland's AQ_DRM_DEVICES (aquamarine splits the list on ':',
    # so /dev/dri/by-path names - which contain ':' - cannot be used)
    ACTION=="add|change", SUBSYSTEM=="drm", KERNEL=="card[0-9]", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x7550", SYMLINK+="dri/egpu"
    ACTION=="add|change", SUBSYSTEM=="drm", KERNEL=="card[0-9]", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x1586", SYMLINK+="dri/igpu"

    # comma panda
    SUBSYSTEM=="usb", ATTRS{idVendor}=="0483", ATTRS{idProduct}=="df11", MODE="0666"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="3801", ATTRS{idProduct}=="ddcc", MODE="0666"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="3801", ATTRS{idProduct}=="ddee", MODE="0666"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="bbaa", ATTRS{idProduct}=="ddcc", MODE="0666"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="bbaa", ATTRS{idProduct}=="ddee", MODE="0666"

    # viture pro xr (35ca:101d)
    SUBSYSTEM=="usb", ATTRS{idVendor}=="35ca", ATTRS{idProduct}=="101d", MODE="0666"

    # dji osmo pocket 3 (2ca3:0023)
    SUBSYSTEM=="usb", ATTRS{idVendor}=="2ca3", ATTRS{idProduct}=="0023", MODE="0666"

    # mic mute led
    ACTION=="add", SUBSYSTEM=="leds", KERNEL=="*micmute*", RUN+="${pkgs.coreutils}/bin/chmod g+w /sys/class/leds/%k/brightness", RUN+="${pkgs.coreutils}/bin/chgrp audio /sys/class/leds/%k/brightness"

    # usbgpu
    SUBSYSTEM=="usb", ATTR{idVendor}=="add1", ATTR{idProduct}=="0001", MODE="0666"
    SUBSYSTEM=="usb", ATTR{idVendor}=="174c", ATTR{idProduct}=="2463", MODE="0666"

    # qudelix t71
    SUBSYSTEM=="usb", ATTR{idVendor}=="1fc9", ATTR{manufacturer}=="Qudelix,Inc.", MODE="0666", GROUP="plugdev", TAG+="uaccess", TAG+="udev-acl"
    SUBSYSTEM=="hidraw", KERNEL=="hidraw*", ATTRS{idVendor}=="1fc9", MODE="0666", GROUP="plugdev"
    SUBSYSTEM=="usb", ATTR{idVendor}=="1fc9", ATTR{manufacturer}=="Qudelix,Inc.", ENV{DEVTYPE}=="usb_device", MODE="0666", GROUP="plugdev", TAG+="uaccess"

    # sunxi fel
    SUBSYSTEM=="usb", ATTRS{idVendor}=="1f3a", ATTRS{idProduct}=="efe8", MODE="0666", TAG+="uaccess"

    # test
    SUBSYSTEM=="usb", ATTRS{idVendor}=="1209", ATTRS{idProduct}=="0001", MODE="0666", TAG+="uaccess"

    # niemb
    SUBSYSTEM=="block", ATTRS{idVendor}=="0525", ATTRS{idProduct}=="a4a5", ATTRS{serial}=="NIEMB-SD-*", ENV{UDISKS_IGNORE}="1", MODE="0666", TAG+="uaccess"
  '';
  services.udev.packages = with pkgs; [
    openocd
    platformio-core
    # ss.xencelabs
  ];

  services.fwupd.enable = true;

  services.fprintd.enable = true;

  services.printing.enable = false;
  services.printing.drivers = with pkgs; [
    gutenprint
    gutenprintBin
    hplip
    foo2zjs
  ];

  services.gvfs.enable = true;

  services.sunshine = {
    enable = true;
    autoStart = true;
    capSysAdmin = true;
  };

  services.hardware.bolt.enable = true;

  services.lact.enable = true;

  security.wrappers."gsr-kms-server" = {
    owner = "root";
    group = "root";
    capabilities = "cap_sys_admin+ep";
    source = "${pkgs.gpu-screen-recorder}/bin/gsr-kms-server";
  };

  virtualisation = {
    libvirtd = {
      enable = true;
      qemu = {
        swtpm.enable = true;
      };

      onBoot = "ignore";
      onShutdown = "shutdown";
    };

    docker = {
      enable = true;
      enableOnBoot = false;
    };

    # waydroid.enable = true;
    # lxd.enable = true;
  };

  # fileSystems."/mnt/ss/infra0/nas0" = {
  #   device = "10.11.235.1:/";
  #   fsType = "nfs";
  #   options = ["x-systemd.automount" "noauto" "x-systemd.idle-timeout=600"];
  # };

  # add i2c group
  users.groups.i2c = { };
  users.users.woze.extraGroups = [
    "docker"
    "libvirtd"
    "video"
    "render"
    "vboxusers"
    "libvirt"
    "corectrl"
    "adbusers"
    "wireshark"
    "kvm"
    "i2c"
  ];
  home-manager.users.woze = ./home.nix;

  system.stateVersion = "22.11";
}
