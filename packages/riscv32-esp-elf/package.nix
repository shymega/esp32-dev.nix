{
  callPackage,
  crosstool-ng-xtensa,
}:
callPackage ../crosstool-ng-xtensa/esp-toolchain.nix {
  inherit crosstool-ng-xtensa;
  target = "riscv32-esp-elf";
  # The sample also builds a second binutils for ESP32-P4 revisions before
  # v3 (xespv2p1), selected by Rust wrappers that it builds after fetching
  # rustup from the network. Leave both out.
  extraConfig = ''
    # CT_BINUTILS_XESPV2P1 is not set
  '';

  machine = "RISC-V";
  smokeTests = {
    esp32c3 = {
      prefix = "riscv32-esp-elf";
      flags = "-march=rv32imc_zicsr_zifencei -mabi=ilp32";
    };
    esp32c6 = {
      prefix = "riscv32-esp-elf";
      flags = "-march=rv32imac_zicsr_zifencei_zaamo_zalrsc -mabi=ilp32";
    };
  };
}
