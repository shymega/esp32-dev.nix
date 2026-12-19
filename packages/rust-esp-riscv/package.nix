{
  lib,
  fenix,
  runCommand,
}: let
  # Upstream Rust ships std for Espressif's RISC-V chips on stable:
  # riscv32imc (C2/C3), riscv32imac (C6/H2) and riscv32imafc (P4).
  targets = [
    "riscv32imc-unknown-none-elf"
    "riscv32imac-unknown-none-elf"
    "riscv32imafc-unknown-none-elf"
  ];

  toolchain = fenix.combine (
    [
      (fenix.stable.withComponents [
        "cargo"
        "rustc"
        "rust-src"
      ])
    ]
    ++ map (target: fenix.targets.${target}.stable.rust-std) targets
  );
in
  toolchain.overrideAttrs (old: {
    name = "rust-esp-riscv";
    passthru =
      (old.passthru or {})
      // {
        tests.no-std = runCommand "rust-esp-riscv-test-no-std" {} ''
          cat > lib.rs <<'EOF'
          #![no_std]
          #[panic_handler]
          fn panic(_: &core::panic::PanicInfo) -> ! {
              loop {}
          }
          #[no_mangle]
          pub extern "C" fn add(a: u32, b: u32) -> u32 {
              a.wrapping_add(b)
          }
          EOF
          ${lib.concatMapStrings (target: ''
              ${toolchain}/bin/rustc --edition 2021 -O --crate-type staticlib --target ${target} lib.rs -o lib-${target}.a
            '')
            targets}
          touch $out
        '';
      };
  })
