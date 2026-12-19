{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  rustPackages_1_100,
  llvmPackages_23,
  wrapRustcWith,
  symlinkJoin,
  makeWrapper,
  runCommandCC,
}: let
  # esp-rs' fork of rustc, from the branch rust-build's v${version} release is
  # built from. The fork has no tags, so there is no updateScript.
  version = "1.100.0.0";

  # The fork is built by overriding nixpkgs' rustc of the same minor version.
  inherit (rustPackages_1_100) cargo;

  src = fetchFromGitHub {
    owner = "esp-rs";
    repo = "rust";
    rev = "860c29730837cf4d09ed05567438603730388d2a"; # esp-1.100.0.0
    hash = "sha256-xko6755dA9aK4Bz1CTNutbkpmpsTgaZAdiGYuG8tZRg=";
  };

  # The LLVM the fork's src/llvm-project submodule pins: esp-rs' LLVM fork,
  # Espressif's release/esp_23.x (at 4ba00cd4) plus three Xtensa/RISC-V
  # fixes. It is not on any Espressif branch or tag. Built like `esp-clang`,
  # from nixpkgs' LLVM 23 package set; Xtensa is an experimental target.
  llvmSrc = fetchFromGitHub {
    owner = "MabezDev";
    repo = "llvm-project";
    rev = "55411b076f99b6f1f0715380373fba59c8cb0352"; # esp_23.x-4ba00cd-xtensa-r32-relocscan
    hash = "sha256-BUtwXNrZ4FgEVewWrzIZvVLRhlinz721/hvycu32o6g=";
  };
  llvmPackages =
    (llvmPackages_23.override {
      monorepoSrc = llvmSrc;
      version = "23.1.2";
      devExtraCmakeFlags = [
        (lib.cmakeFeature "LLVM_TARGETS_TO_BUILD" "X86;RISCV")
        (lib.cmakeFeature "LLVM_EXPERIMENTAL_TARGETS_TO_BUILD" "Xtensa")
      ];
    }).overrideScope (final: prev: {
      # Use this set's own tblgen rather than the stock LLVM 23 one.
      libllvm =
        (prev.libllvm.override {buildLlvmPackages = final;}).overrideAttrs {
          # The upstream test suite assumes all targets are built.
          doCheck = false;
        };
    });

  # The one submodule std needs. The others (books, cargo, ...) are not
  # needed for the tools built here.
  backtrace = fetchFromGitHub {
    owner = "rust-lang";
    repo = "backtrace-rs";
    rev = "d902726a1dcdc1e1c66f73d1162181b5423c645b";
    hash = "sha256-MMyY73c7q3bRXJqXkRT1Jz2xhCE1PPvsQNQkLv3V+Co=";
  };

  # Release tarballs ship a `vendor` directory; a git checkout does not, so
  # vendor each cargo workspace the build uses and merge them.
  vendor = name: cargoRoot: hash:
    rustPlatform.fetchCargoVendor {
      name = "rustc-esp-${version}-${name}";
      inherit src cargoRoot hash;
    };
  vendorDirs = {
    root = vendor "root" "." "sha256-fEjuvjY7X4uv++uSELkhgrqhDYMtmjD1w2FeWsleFwg=";
    library = vendor "library" "library" "sha256-+yW8pTLr0EY6OFn34btYVDZ2L7YeRFfE1lAOum68cbs=";
    bootstrap = vendor "bootstrap" "src/bootstrap" "sha256-NoovHdDX71rXbL61fU6ZvCVfH5N2Skj4ddms4ZjoUMs=";
    rust-analyzer = vendor "rust-analyzer" "src/tools/rust-analyzer" "sha256-9f66oV3CyRS7y43JoLc+bf2D6P/EHKKpdpWQrgJ4TyI=";
  };

  llvmShared = llvmPackages.libllvm;

  rustc-unwrapped = assert lib.versions.majorMinor version == lib.versions.majorMinor cargo.version;
    (rustPackages_1_100.rustc-unwrapped.override {
      llvmShared = llvmShared;
      llvmSharedForBuild = llvmShared;
      llvmSharedForHost = llvmShared;
      llvmSharedForTarget = llvmShared;
    }).overrideAttrs (old: {
      pname = "rustc-esp";
      inherit version src;

      postUnpack = ''
        cp -r --no-preserve=mode ${backtrace}/. $sourceRoot/library/backtrace
        # compiler-rt for compiler_builtins and the profiler, libunwind for rust-src
        mkdir -p $sourceRoot/src/llvm-project
        cp -r --no-preserve=mode ${llvmSrc}/{compiler-rt,libunwind} $sourceRoot/src/llvm-project/

        mkdir $sourceRoot/vendor
        for dir in ${lib.concatStringsSep " " (lib.attrValues vendorDirs)}; do
          for crate in $dir/source-registry-0/*/; do
            crate=''${crate%/}
            [ -e $sourceRoot/vendor/''${crate##*/} ] || ln -s $crate $sourceRoot/vendor/
          done
        done

        # dist rust-src vendors std's dependencies from library/vendor, as
        # set up in release tarballs.
        # (Copied: rust-src's tarball must not contain symlinks.)
        mkdir $sourceRoot/library/.cargo
        cp -r --no-preserve=mode ${vendorDirs.library}/source-registry-0 $sourceRoot/library/vendor
        cat > $sourceRoot/library/.cargo/config.toml <<EOF
        [source.crates-io]
        replace-with = "vendored-sources"
        [source.vendored-sources]
        directory = "vendor"
        EOF
      '';

      # COPYRIGHT.html is generated from the metadata of every workspace in the
      # tree (cargo, rustbook, rustc-perf, ...), which would need all their
      # submodules and dependencies vendored. Skip it.
      postPatch =
        old.postPatch
        + ''
          substituteInPlace src/bootstrap/src/core/build_steps/dist.rs \
            --replace-fail "builder.ensure(super::run::GenerateCopyright)" "Vec::<PathBuf>::new()"
        '';

      configureFlags =
        map (
          flag:
            if lib.hasPrefix "--release-channel=" flag
            then "--release-channel=nightly"
            # The Xtensa targets are tier 3: users build std with -Zbuild-std.
            else if lib.hasPrefix "--target=" flag
            then "--target=${stdenv.hostPlatform.rust.rustcTargetSpec}"
            else flag
        )
        old.configureFlags
        ++ [
          "--release-description=${version}"
          "--disable-docs"
          "--set=build.submodules=false"
          "--set=llvm.download-ci-llvm=false"
        ];

      outputs = ["out" "man"];

      postInstall =
        old.postInstall
        + ''
          python x.py dist rust-src
          tar xf build/dist/rust-src-*.tar.gz
          cp -r rust-src-*/rust-src/lib/* $out/lib/

          # rust-src ships std's dependencies in library/vendor, but cargo
          # does not use them for -Zbuild-std. Point std's workspace at them
          # so it works offline; see patch-std-workspace.py. Cargo warns about
          # the patches a given build does not use (std's dev-dependencies).
          library=$out/lib/rustlib/src/rust/library
          python ${./patch-std-workspace.py} $library
          CARGO_HOME=$TMPDIR/cargo-home ${lib.getExe cargo} generate-lockfile --offline \
            --manifest-path $library/Cargo.toml
        '';

      # Drop nixpkgs' rustc tests (fd, firefox, ...), they use nixpkgs' rustc.
      passthru = old.passthru // {tests = {};};

      meta =
        old.meta
        // {
          description = "esp-rs' Rust compiler fork with Xtensa support";
          homepage = "https://github.com/esp-rs/rust";
        };
    });

  rustc = wrapRustcWith {
    inherit rustc-unwrapped;
    sysroot = null;
  };

  toolchain = symlinkJoin {
    pname = "rust-esp";
    inherit version;

    # nixpkgs' cargo is built from the same commit as esp-rs' cargo
    # submodule, and accepts -Z flags such as -Zbuild-std.
    paths = [
      rustc
      cargo
    ];

    nativeBuildInputs = [makeWrapper];

    # nixpkgs' cargo falls back to its own rustc on PATH.
    postBuild = ''
      wrapProgram $out/bin/cargo --prefix PATH : $out/bin
    '';

    passthru = {
      inherit rustc-unwrapped vendorDirs;
      llvm = llvmShared;

      # Build core and alloc for each Xtensa target with -Zbuild-std, offline,
      # in a crate that also depends on cfg-if from its own vendored source:
      # std's dependencies must come from rust-src without replacing the
      # user's crates.io. Build scripts need a host cc.
      tests.xtensa = runCommandCC "rust-esp-test-xtensa" {nativeBuildInputs = [toolchain];} ''
        export CARGO_HOME=$PWD/cargo-home
        mkdir -p $CARGO_HOME user-vendor smoke/src
        ln -s ${vendorDirs.root}/source-registry-0/cfg-if-1.* user-vendor/
        cat > $CARGO_HOME/config.toml <<EOF
        [source.crates-io]
        replace-with = "user-vendor"
        [source.user-vendor]
        directory = "$PWD/user-vendor"
        EOF
        cd smoke
        cat > Cargo.toml <<EOF
        [package]
        name = "smoke"
        version = "0.1.0"
        edition = "2021"
        [dependencies]
        cfg-if = "1"
        EOF
        cat > src/lib.rs <<EOF
        #![no_std]
        extern crate alloc;
        cfg_if::cfg_if! {
            if #[cfg(target_arch = "xtensa")] {
                pub const XTENSA: bool = true;
            }
        }
        #[panic_handler]
        fn panic(_: &core::panic::PanicInfo) -> ! {
            loop {}
        }
        pub fn len(v: &alloc::vec::Vec<u8>) -> usize {
            v.len() + XTENSA as usize
        }
        EOF
        for target in xtensa-esp32-none-elf xtensa-esp32s2-none-elf xtensa-esp32s3-none-elf; do
          cargo build --offline --release -Zbuild-std=core,alloc --target $target
        done
        touch $out
      '';
    };

    meta = {
      description = "Rust toolchain (rustc, cargo, rust-src) for Espressif's Xtensa chips";
      homepage = "https://github.com/esp-rs/rust";
      license = with lib.licenses; [
        mit
        asl20
      ];
      platforms = lib.platforms.linux;
      mainProgram = "rustc";
    };
  };
in
  toolchain
