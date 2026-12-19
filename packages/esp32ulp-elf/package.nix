{
  lib,
  stdenv,
  fetchFromGitHub,
  nix-update-script,
  runCommand,
  bison,
  flex,
  perl,
  texinfo,
  zlib,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "esp32ulp-elf";
  version = "2.38_20240113";

  src = fetchFromGitHub {
    owner = "espressif";
    repo = "binutils-gdb";
    tag = "esp32ulp-elf-${finalAttrs.version}";
    hash = "sha256-eILsQ6Rf7j+b8P+9hQpZJRNeZ/U2eobpAv/v5rtGldE=";
  };

  # Report the release version in `--version`, as Espressif's CI does.
  postPatch = ''
    sed -ri 's/(.*)(bfd_version_string=)(.*)( ;\\)$/\1\2"\\"${finalAttrs.version}\\""\4/' bfd/Makefile.in
  '';

  # The bundled config.sub knows the esp32ulp target; the upstream one does not.
  dontUpdateAutotoolsGnuConfigScripts = true;

  nativeBuildInputs = [
    bison
    flex
    perl
    texinfo
  ];

  buildInputs = [zlib];

  # Options from Espressif's CI (.gitlab-ci.yml at the release tag).
  configureFlags = [
    "--target=esp32ulp-elf"
    "--disable-doc"
    "--disable-gdb"
    "--disable-libdecnumber"
    "--disable-readline"
    "--disable-sim"
    "--disable-werror"
    "--disable-nls"
  ];

  enableParallelBuilding = true;

  passthru = {
    updateScript = nix-update-script {extraArgs = ["--version-regex=esp32ulp-elf-(.*)"];};
    tests.assemble-link = runCommand "esp32ulp-elf-test" {nativeBuildInputs = [finalAttrs.finalPackage];} ''
      esp32ulp-elf-as --version | grep -F "${finalAttrs.version}"
      cat > test.S <<'EOS'
        .text
        .global entry
      entry:
        move r0, 1
        halt
      EOS
      for cpu in esp32 esp32s2; do
        esp32ulp-elf-as --mcpu=$cpu -o test-$cpu.o test.S
        esp32ulp-elf-ld -e entry -o test-$cpu.elf test-$cpu.o
        esp32ulp-elf-nm test-$cpu.elf | grep -q " T entry"
      done
      touch $out
    '';
  };

  meta = {
    description = "GNU binutils for the ESP32/ESP32-S2/ESP32-S3 ULP coprocessor";
    homepage = "https://github.com/espressif/binutils-gdb";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    mainProgram = "esp32ulp-elf-as";
  };
})
