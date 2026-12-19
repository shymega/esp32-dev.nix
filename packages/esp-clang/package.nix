{
  lib,
  llvmPackages_19,
  fetchFromGitHub,
  symlinkJoin,
  runCommand,
  nix-update-script,
}: let
  version = "19.1.2_20250312";

  src = fetchFromGitHub {
    owner = "espressif";
    repo = "llvm-project";
    tag = "esp-${version}";
    hash = "sha256-0jYURql4bHn7MME2QdMawwP5nc1xjVUDDsPuf4M15OE=";
  };

  # The version ESP-IDF v5.5.1 expects (tools/tools.json), built with
  # nixpkgs' LLVM 19 package set. Xtensa is an experimental target in
  # Espressif's fork, so it has to be requested explicitly.
  llvmPackages =
    (llvmPackages_19.override {
      monorepoSrc = src;
      version = lib.head (lib.splitString "_" version);
      devExtraCmakeFlags = [
        (lib.cmakeFeature "LLVM_TARGETS_TO_BUILD" "X86;RISCV")
        (lib.cmakeFeature "LLVM_EXPERIMENTAL_TARGETS_TO_BUILD" "Xtensa")
      ];
    }).overrideScope (final: prev: {
      # Use this set's own tblgen rather than the stock LLVM 19 one.
      libllvm =
        (prev.libllvm.override {buildLlvmPackages = final;}).overrideAttrs {
          # The upstream test suite assumes all targets are built.
          doCheck = false;
        };
      libclang = prev.libclang.override {buildLlvmPackages = final;};
      lld = prev.lld.override {buildLlvmPackages = final;};
    });
in
  symlinkJoin {
    pname = "esp-clang";
    inherit version src;

    paths = with llvmPackages; [
      llvm
      clang-unwrapped
      lld
    ];

    passthru = {
      inherit llvmPackages;
      tests.xtensa = runCommand "esp-clang-test-xtensa" {} ''
        ${llvmPackages.llvm}/bin/llc --version | grep -q xtensa
        echo 'int add(int a, int b) { return a + b; }' > add.c
        ${llvmPackages.clang-unwrapped}/bin/clang --target=xtensa-esp32-elf -O2 -c add.c
        ${llvmPackages.clang-unwrapped}/bin/clang --target=riscv32-esp-elf -O2 -c add.c
        touch $out
      '';
      updateScript = nix-update-script {
        extraArgs = ["--version-regex" "esp-(19\\..*)"];
      };
    };

    meta = {
      description = "Espressif's LLVM/Clang fork with Xtensa and RISC-V support";
      homepage = "https://github.com/espressif/llvm-project";
      license = with lib.licenses; [
        ncsa
        asl20
        llvm-exception
      ];
      platforms = lib.platforms.linux;
      mainProgram = "clang";
    };
  }
