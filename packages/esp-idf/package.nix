{
  lib,
  stdenv,
  fetchFromGitHub,
  nix-update-script,
  makeWrapper,
  runCommand,
  python3,
  cmake,
  ninja,
  git,
}: let
  python = python3.override {
    self = python;
    packageOverrides = import ./python-packages.nix {inherit lib;};
  };

  # tools/requirements/requirements.core.txt
  pythonEnv = python.withPackages (ps:
    with ps; [
      click
      construct
      cryptography
      esp-coredump
      esp-idf-diag
      esp-idf-kconfig
      esp-idf-monitor
      esp-idf-nvs-partition-gen
      esp-idf-panic-decoder
      esp-idf-size
      esptool
      freertos-gdb
      idf-component-manager
      packaging
      psutil
      pyclang
      pyelftools
      pyparsing
      pyserial
      rich
      setuptools
    ]);

  # Host tools needed by `idf.py build`. Cross toolchains (GCC, GDB, ULP,
  # OpenOCD, clang) are deliberately not included: add the ones for your
  # target next to `esp-idf` in your devShell.
  buildTools = [cmake ninja git];
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "esp-idf";
    version = "5.5.1";

    src = fetchFromGitHub {
      owner = "espressif";
      repo = "esp-idf";
      tag = "v${finalAttrs.version}";
      hash = "sha256-vZ/ZMrOYIgHq0fHnFSN5GLQfYREnf/0PcQI5QllxpTM=";
      fetchSubmodules = true;
    };

    inherit pythonEnv;

    nativeBuildInputs = [makeWrapper];

    propagatedBuildInputs = buildTools ++ [pythonEnv];

    # Exports IDF_PATH and IDF_PYTHON_ENV_PATH, as `export.sh` would.
    setupHook = ./setup-hook.sh;

    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall

      cp -r . $out

      # The source has no .git, so tell CMake and idf.py the version the way
      # Espressif's release archives do.
      echo "v${finalAttrs.version}" > $out/version.txt

      # The Python env is complete and its packages' versions are pinned here,
      # so skip the check against the constraints file that `install.sh`
      # downloads; the requirements themselves are still checked.
      makeWrapper ${pythonEnv.interpreter} $out/bin/idf.py \
        --add-flags $out/tools/idf.py \
        --set IDF_PATH $out \
        --set IDF_PYTHON_ENV_PATH ${pythonEnv} \
        --set-default IDF_PYTHON_CHECK_CONSTRAINTS no \
        --prefix PATH : ${lib.makeBinPath (buildTools ++ [pythonEnv])}

      runHook postInstall
    '';

    # The tree ships prebuilt target libraries and blobs: leave it as is.
    dontStrip = true;
    dontPatchELF = true;
    dontPatchShebangs = true;

    passthru = {
      updateScript = nix-update-script {};
      tests = {
        idf-py = runCommand "esp-idf-test-idf-py" {nativeBuildInputs = [finalAttrs.finalPackage];} ''
          export HOME=$TMPDIR
          idf.py --version | tee version
          grep -Fx "ESP-IDF v${finalAttrs.version}" version
          idf.py --help | tee help
          grep -q "^  all .*Aliases: build" help
          for cmd in set-target menuconfig flash monitor size; do
            grep -q "^  $cmd " help
          done
          python -c "import esp_idf_monitor, esptool, idf_component_manager, kconfgen"
          python $IDF_PATH/tools/idf_tools.py check-python-dependencies
          touch $out
        '';
      };
    };

    meta = {
      description = "Espressif IoT Development Framework, the SDK for ESP32 chips";
      homepage = "https://github.com/espressif/esp-idf";
      changelog = "https://github.com/espressif/esp-idf/releases/tag/v${finalAttrs.version}";
      license = lib.licenses.asl20;
      platforms = lib.platforms.linux;
      mainProgram = "idf.py";
    };
  })
