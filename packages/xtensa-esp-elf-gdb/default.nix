{
  pkgs,
  perSystem,
  ...
}:
pkgs.callPackage ../riscv32-esp-elf-gdb/package.nix {
  arch = "xtensa";
  inherit (perSystem.self) xtensa-dynconfig;
}
