{
  lib,
  stdenvNoCC,
  fetchurl,
  nix-update-script,
  runCommand,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "esp-rom-elfs";
  # The version ESP-IDF v5.5.1 expects, from its tools/tools.json.
  version = "20241011";

  # Upstream's published ROM ELF files, used as data to decode ROM addresses
  # in backtraces and core dumps; nothing here runs on the host.
  src = fetchurl {
    url = "https://github.com/espressif/esp-rom-elfs/releases/download/${finalAttrs.version}/esp-rom-elfs-${finalAttrs.version}.tar.gz";
    hash = "sha256-kh8AAWSkIcdij7/uVbFzOEqvqlGIOtxlzSe/mwr56ak=";
  };

  # The archive has no top-level directory.
  sourceRoot = ".";

  # Exports ESP_ROM_ELF_DIR, as `export.sh` would.
  setupHook = ./setup-hook.sh;

  installPhase = ''
    runHook preInstall
    install -Dm444 -t $out/share/esp-rom-elfs *.elf
    runHook postInstall
  '';

  dontStrip = true;

  passthru = {
    updateScript = nix-update-script {};
    tests.setup-hook = runCommand "esp-rom-elfs-test-setup-hook" {nativeBuildInputs = [finalAttrs.finalPackage];} ''
      [ "$ESP_ROM_ELF_DIR" = "${finalAttrs.finalPackage}/share/esp-rom-elfs/" ]
      ls "$ESP_ROM_ELF_DIR"esp32c3_rev*_rom.elf
      touch $out
    '';
  };

  meta = {
    description = "ROM ELF files of Espressif chips, for decoding ROM backtraces";
    homepage = "https://github.com/espressif/esp-rom-elfs";
    license = lib.licenses.asl20;
    sourceProvenance = [lib.sourceTypes.binaryFirmware];
    platforms = lib.platforms.all;
  };
})
