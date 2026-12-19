{
  callPackage,
  crosstool-ng-xtensa,
}:
callPackage ../crosstool-ng-xtensa/esp-toolchain.nix {
  inherit crosstool-ng-xtensa;
  target = "xtensa-esp-elf";

  # xtensa-dynconfig is built in place, so it needs a writable copy.
  preConfigure = ''
    cp -r ${crosstool-ng-xtensa}/share/crosstool-ng/{xtensa-dynconfig,overlays} $TMPDIR/
    chmod -R u+w $TMPDIR/{xtensa-dynconfig,overlays}
  '';

  # The sample builds Rust wrappers (fetching rustup from the network) for
  # the per-chip tool names; makeWrapper does the same job below.
  extraConfig = ''
    CT_XTENSA_DYNCONFIG_LOCATION="$TMPDIR/xtensa-dynconfig"
    CT_XTENSA_DYNCONFIG_CONF_DIR="$TMPDIR/overlays"
    CT_XTENSA_ESP_BIN_WRAPPERS_LOCATION=""
  '';

  # Like Espressif's wrappers: xtensa-<chip>-elf-<tool> runs
  # xtensa-esp-elf-<tool> with the chip's dynconfig, and compilers also get
  # -mdynconfig to pick the chip's multilibs.
  postInstall = ''
    for chip in esp32 esp32s2 esp32s3; do
      for tool in $out/bin/xtensa-esp-elf-*; do
        name=''${tool##*/xtensa-esp-elf-}
        [[ $name == ct-ng.config ]] && continue
        flags=()
        if [[ $name =~ ^(cc|gcc|g\+\+|c\+\+|gcc-[0-9].*)$ ]]; then
          flags=(--add-flags "-mdynconfig=xtensa_$chip.so")
        fi
        makeWrapper $tool $out/bin/xtensa-$chip-elf-$name \
          --set XTENSA_GNU_CONFIG $out/lib/xtensa_$chip.so "''${flags[@]}"
      done
    done
  '';

  machine = "Tensilica Xtensa Processor";
  smokeTests = {
    esp32 = {
      prefix = "xtensa-esp32-elf";
      flags = "";
    };
    esp32s3 = {
      prefix = "xtensa-esp32s3-elf";
      flags = "";
    };
  };
}
