# Espressif's GDB, shared by riscv32-esp-elf-gdb and xtensa-esp-elf-gdb.
{
  lib,
  stdenv,
  fetchFromGitHub,
  nix-update-script,
  runCommand,
  makeWrapper,
  bison,
  flex,
  perl,
  texinfo,
  expat,
  gmp,
  mpfr,
  ncurses,
  python3,
  xz,
  zlib,
  zstd,
  arch ? "riscv32",
  xtensa-dynconfig ? null,
}: let
  target = "${arch}-esp-elf";
  isXtensa = arch == "xtensa";
  xtensaChips = ["esp32" "esp32s2" "esp32s3"];
in
  assert isXtensa -> xtensa-dynconfig != null;
    stdenv.mkDerivation (finalAttrs: {
      pname = "${target}-gdb";
      version = "16.2_20250324";

      src = fetchFromGitHub {
        owner = "espressif";
        repo = "binutils-gdb";
        tag = "esp-gdb-v${finalAttrs.version}";
        hash = "sha256-Zw01c4JSb3HQp7vz9XVNkc0XmDOhznsPEws1kdmTETk=";
      };

      # Espressif's CI writes the release version into version.in.
      postPatch = ''
        echo ${finalAttrs.version} > gdb/version.in
      '';

      nativeBuildInputs =
        [
          bison
          flex
          perl
          texinfo
        ]
        ++ lib.optional isXtensa makeWrapper;

      buildInputs = [
        expat
        gmp
        mpfr
        ncurses
        python3
        xz
        zlib
        zstd
      ];

      # Based on build_esp_gdb.sh at the release tag. gdbserver is left out:
      # it runs on a Linux target, and these are bare-metal targets debugged
      # through OpenOCD (configure reports no gdbserver support for them, and
      # Espressif's releases ship none).
      configureFlags = [
        "--target=${target}"
        "--disable-werror"
        "--disable-sim"
        "--disable-nls"
        "--disable-binutils"
        "--disable-ld"
        "--disable-gas"
        "--disable-gprof"
        "--disable-gprofng"
        "--disable-source-highlight"
        "--with-expat"
        "--with-python=${python3.interpreter}"
        "--with-system-zlib"
        "--with-curses"
        "--enable-tui"
        "--with-pkgversion=esp-gdb"
      ];

      enableParallelBuilding = true;

      # Drop docs for the bundled libraries, which collide with binutils.
      postInstall =
        ''
          rm $out/share/info/{bfd,ctf-spec,sframe-spec}.info
        ''
        # Xtensa GDB is generic: the chip's core configuration is loaded at
        # runtime from the dynconfig library named by XTENSA_GNU_CONFIG.
        # xtensa-esp-elf-gdb defaults to ESP32, and xtensa-<chip>-elf-gdb
        # (as installed by Espressif) selects a specific chip.
        + lib.optionalString isXtensa ''
          wrapProgram $out/bin/${target}-gdb \
            --set-default XTENSA_GNU_CONFIG ${xtensa-dynconfig}/lib/xtensa_esp32.so
          ${lib.concatMapStrings (chip: ''
              makeWrapper $out/bin/.${target}-gdb-wrapped $out/bin/xtensa-${chip}-elf-gdb \
                --set XTENSA_GNU_CONFIG ${xtensa-dynconfig}/lib/xtensa_${chip}.so
            '')
            xtensaChips}
        ''
        # ESP-IDF's tools.json checks the version with <target>-gdb-no-python.
        + ''
          ln -s ${target}-gdb $out/bin/${target}-gdb-no-python
        '';

      passthru = {
        updateScript = nix-update-script {extraArgs = ["--version-regex=esp-gdb-v(.*)"];};
        tests.version = runCommand "${finalAttrs.pname}-test" {nativeBuildInputs = [finalAttrs.finalPackage];} (''
            export HOME=$TMPDIR
            ${target}-gdb --version | grep -F "GNU gdb (esp-gdb) ${finalAttrs.version}"
            ${target}-gdb --batch -ex 'show version' | grep -F "esp-gdb"
            ${target}-gdb --batch -ex 'python print("python ok")' | grep -F "python ok"
            ${target}-gdb-no-python --version | grep -F "GNU gdb (esp-gdb) ${finalAttrs.version}"
          ''
          # Registers that only exist in each chip's core configuration.
          + lib.optionalString isXtensa ''
            regs() { "$@" --batch -ex 'maint print registers' | awk '{print $1}'; }
            regs ${target}-gdb | grep -x expstate >/dev/null
            regs ${target}-gdb-no-python | grep -x expstate >/dev/null
            regs xtensa-esp32-elf-gdb | grep -x expstate >/dev/null
            regs xtensa-esp32s2-elf-gdb | grep -x gpio_out >/dev/null
            regs xtensa-esp32s3-elf-gdb | grep -x q0 >/dev/null
          ''
          + ''
            touch $out
          '');
      };

      meta = {
        description = "GDB for Espressif ${
          if isXtensa
          then "Xtensa (ESP32/ESP32-S2/ESP32-S3)"
          else "RISC-V"
        } chips";
        homepage = "https://github.com/espressif/binutils-gdb";
        license = lib.licenses.gpl3Plus;
        platforms = lib.platforms.linux;
        mainProgram = "${target}-gdb";
      };
    })
