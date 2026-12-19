{
  lib,
  stdenv,
  fetchFromGitHub,
  nix-update-script,
}: let
  # Chip configuration overlays, pinned to the commit Espressif's GDB
  # (esp-gdb-v16.2_20250324) uses as a submodule.
  overlays = fetchFromGitHub {
    owner = "espressif";
    repo = "xtensa-overlays";
    rev = "dd1cf19f6eb327a9db51043439974a6de13f5c7f";
    hash = "sha256-guFWS6QAjJ1Z2u2YOIha97EaBGLThWRz6kjrPSf0y9M=";
  };
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "xtensa-dynconfig";
    version = "0-unstable-2023-10-13";

    src = fetchFromGitHub {
      owner = "espressif";
      repo = "xtensa-dynconfig";
      rev = "905b913aa65638be53ac22029c379fa16dab31db";
      hash = "sha256-QCWSo3fmr0g/dDYz81i/fttlDgGCAwcBtIMWTVg1ufg=";
    };

    makeFlags = [
      "CONF_DIR=${overlays}"
      "PREFIX=${placeholder "out"}"
    ];

    passthru = {
      inherit overlays;
      updateScript = nix-update-script {extraArgs = ["--version=branch"];};
    };

    meta = {
      description = "Xtensa dynamic configuration libraries (xtensa_esp32.so etc.) for Espressif's GNU toolchain";
      homepage = "https://github.com/espressif/xtensa-dynconfig";
      license = lib.licenses.gpl3Plus;
      platforms = lib.platforms.linux;
      # xtensa-esp-elf installs the same lib/xtensa_<chip>.so files, built
      # from the same sources; let it win when both are in one profile.
      priority = 10;
    };
  })
