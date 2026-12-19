# Python packages ESP-IDF needs that nixpkgs does not provide (or provides
# in a version outside ESP-IDF's constraints), as a `packageOverrides` for
# `python3.override`. Versions are the newest allowed by
# https://dl.espressif.com/dl/esp-idf/espidf.constraints.v5.5.txt, which is
# what `install.sh` would install for ESP-IDF v5.5.
{lib}: self: super: let
  # All of these are pure-Python setuptools sdists published by Espressif on
  # PyPI. Their test suites need hardware, toolchains or network access, so
  # only check that the modules import.
  espPythonPackage = {
    pname,
    version,
    hash,
    dependencies ? [],
    pythonImportsCheck ? [(lib.replaceStrings ["-"] ["_"] pname)],
    homepage ? "https://github.com/espressif/${pname}",
    license ? lib.licenses.asl20,
  }:
    self.buildPythonPackage {
      inherit pname version dependencies pythonImportsCheck;
      pyproject = true;

      src = self.fetchPypi {
        pname = lib.replaceStrings ["-"] ["_"] pname;
        inherit version hash;
      };

      build-system = with self; [setuptools wheel];

      doCheck = false;

      meta = {inherit homepage license;};
    };
in {
  # esptool 4.x needs bitstring <5, and nixpkgs ships 5.x. 4.3.1 is within
  # ESP-IDF's constraints and, unlike 4.4.0, does not need tibs <0.6.
  bitstring = self.buildPythonPackage rec {
    pname = "bitstring";
    version = "4.3.1";
    pyproject = true;

    src = self.fetchPypi {
      inherit pname version;
      hash = "sha256-oIvAnThXIW1MD0EqFhEFbxzCtk/SVPseigr7p8+hqVo=";
    };

    build-system = [self.setuptools];
    dependencies = [self.bitarray];

    doCheck = false;
    pythonImportsCheck = ["bitstring"];

    meta = {
      homepage = "https://github.com/scott-griffiths/bitstring";
      license = lib.licenses.mit;
    };
  };

  esp-pylib = espPythonPackage {
    pname = "esp-pylib";
    version = "1.2.1";
    hash = "sha256-wIVMxXuG4nRen3rIINXV6Knywtk8rxJiPEGbjQjYUvY=";
    # Includes the `cli`, `ide` and `serial` extras, which the other
    # Espressif packages request.
    dependencies = with self; [click pyserial rich rich-click websockets];
  };

  esptool = espPythonPackage {
    pname = "esptool";
    version = "4.14.0";
    hash = "sha256-hDK+vx8aVFGGtie84Wz/ZMsE7fzbBkAcMTAg1pXpXew=";
    dependencies = with self; [
      argcomplete
      bitstring
      cryptography
      ecdsa
      intelhex
      pyserial
      pyyaml
      reedsolo
    ];
    license = lib.licenses.gpl2Plus;
  };

  esp-coredump = espPythonPackage {
    pname = "esp-coredump";
    version = "1.18.1";
    hash = "sha256-oigNt4kJ1fu1BTUIE2QczGGHt25C1doZgJ73/BMQasI=";
    dependencies = with self; [
      click
      construct
      esp-pylib
      esptool
      pygdbmi
      rich
      rich-click
    ];
  };

  esp-idf-diag = espPythonPackage {
    pname = "esp-idf-diag";
    version = "0.2.0";
    hash = "sha256-g6/6mSLnq56eEWg/NQc1b1kDhfc1pDUyRC0tkwGk6KA=";
    dependencies = with self; [pyyaml rich];
  };

  esp-idf-kconfig = espPythonPackage {
    pname = "esp-idf-kconfig";
    version = "2.6.0";
    hash = "sha256-CebsXN5Sj+V3jHtGzx84CTQK+bgdNnqyWNDwwkHWHVc=";
    pythonImportsCheck = ["esp_idf_kconfig" "kconfgen" "menuconfig"];
  };

  esp-idf-monitor = espPythonPackage {
    pname = "esp-idf-monitor";
    version = "1.11.0";
    hash = "sha256-ftCH1KaV11zb18FRnZaArSflRvH90xmkUNHkcOM2+50=";
    dependencies = with self; [
      esp-coredump
      esp-idf-panic-decoder
      esp-pylib
      pyelftools
      pyserial
      rich
      rich-click
    ];
  };

  esp-idf-nvs-partition-gen = espPythonPackage {
    pname = "esp-idf-nvs-partition-gen";
    version = "0.4.0";
    hash = "sha256-Iwd4N3ZH2jIdd68KzswBm5e12cgOGDlTMyW9gfVgLDE=";
    dependencies = with self; [cryptography esp-pylib];
  };

  esp-idf-panic-decoder = espPythonPackage {
    pname = "esp-idf-panic-decoder";
    version = "1.5.0";
    hash = "sha256-ewk/ehul/f135CqWBIe1pDP2Dc2r84zJgXbykfw6iPs=";
    dependencies = with self; [pyelftools pyparsing];
  };

  esp-idf-size = espPythonPackage {
    pname = "esp-idf-size";
    version = "1.8.0";
    hash = "sha256-S761R+USMbAWBBNxOVtRqzAdALKLqAoq5IYizp6MkxE=";
    dependencies = with self; [pyyaml rich];
  };

  idf-component-manager = espPythonPackage {
    pname = "idf-component-manager";
    version = "2.5.3";
    hash = "sha256-dA60MxPd0mus9wBf3kZTwRQSUvhNecuQ7z7TapT1DZU=";
    dependencies = with self; [
      click
      colorama
      jsonref
      pathvalidate
      psutil
      pydantic
      pydantic-core
      pydantic-settings
      pyparsing
      requests
      requests-file
      requests-toolbelt
      ruamel-yaml
      tqdm
      truststore
    ];
  };

  pyclang = espPythonPackage {
    pname = "pyclang";
    version = "0.7.0";
    hash = "sha256-s9SHh7tnSJFk0G7wNDMo1lGDG0Xw62fg/skiHvompfU=";
    dependencies = with self; [esp-pylib rich];
    homepage = "https://github.com/espressif/clang-tidy-runner";
    license = lib.licenses.mit;
  };
}
