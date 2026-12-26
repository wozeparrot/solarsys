{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  llvmPackages,
  elfutils,
  libbpf,
  zlib,
  linuxHeaders,
  pkg-config,
}:
rustPlatform.buildRustPackage rec {
  pname = "packetveil";
  version = "3.0.25";

  src = fetchFromGitHub {
    owner = "sh0rch";
    repo = "packetveil";
    rev = "v${version}";
    hash = "sha256-0/YRG1B+UNWpSuR4lY3NZ5K4lRuVWDmdTCKyL4pKmeo=";
  };

  cargoLock = {
    lockFile = ./Cargo.lock;
  };

  nativeBuildInputs = [
    llvmPackages.clang-unwrapped
    pkg-config
  ];

  buildInputs = [
    elfutils
    libbpf
    zlib
    linuxHeaders
  ];

  # Nix's cc-wrapper injects hardening flags incompatible with -target bpf
  hardeningDisable = [ "zerocallusedregs" ];

  # Provide libbpf headers for BPF program compilation
  CPATH = "${libbpf}/include";

  # libclang path (used by libbpf-cargo for BTF/CO-RE generation)
  LIBCLANG_PATH = "${lib.getLib llvmPackages.libclang}/lib";

  # Avoid git calls during build (no .git in fetched source)
  GUT_VERSION = "v${version}";

  # Fix hardcoded Debian/Ubuntu arch include path in build.rs
  postPatch = ''
    cp ${./Cargo.lock} Cargo.lock
    substituteInPlace build.rs \
      --replace-fail '"-I/usr/include/{}"' '"-I{}"' \
      --replace-fail 'std::env::consts::ARCH.replace("x86_64", "x86_64-linux-gnu")' 'std::env::var("GUT_ARCH_INCLUDE").unwrap_or_default()'
  '';

  GUT_ARCH_INCLUDE = "${linuxHeaders}/include";

  meta = with lib; {
    description = "eBPF WireGuard traffic obfuscator";
    homepage = "https://github.com/sh0rch/packetveil";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "gutd";
  };
}
