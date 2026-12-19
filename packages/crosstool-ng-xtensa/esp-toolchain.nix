# Builds one of Espressif's GCC toolchains from its crosstool-NG sample, with
# every source fetched up front so crosstool-NG never touches the network.
{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  runCommand,
  crosstool-ng-xtensa,
  autoconf,
  automake,
  bison,
  file,
  flex,
  gawk,
  gnum4,
  help2man,
  libtool,
  makeWrapper,
  meson,
  ncurses,
  ninja,
  perl,
  python3,
  rsync,
  texinfo,
  unzip,
  which,
  target,
  # Lines appended to the sample's .config.
  extraConfig ? "",
  preConfigure ? "",
  postInstall ? "",
  # Machine name `readelf -h` prints for the target.
  machine,
  # Smoke tests: name -> { prefix, flags }, compiling and linking C and C++
  # with `<prefix>-gcc`/`<prefix>-g++` and the given flags.
  smokeTests,
}: let
  release = "20250929";

  # Espressif's forks, which the samples check out with git. These become
  # crosstool-NG "custom location" sources.
  forks = {
    BINUTILS = fetchFromGitHub {
      owner = "espressif";
      repo = "binutils-gdb";
      tag = "esp-2.45.0_${release}";
      hash = "sha256-6/HvhRvVqMTCGRH3PBLEYpgLTavwKnE0p2buJ7u4j0U=";
    };
    GCC = fetchFromGitHub {
      owner = "espressif";
      repo = "gcc";
      tag = "esp-15.2.0_${release}";
      hash = "sha256-rhEJPz4sEn//dIOA1HXp/QLCVXQqQEv5c6Aijoe/DgY=";
    };
    NEWLIB = fetchFromGitHub {
      owner = "espressif";
      repo = "newlib-esp32";
      tag = "esp-4.5.0_${release}";
      hash = "sha256-H5cX201fcYQQhpUrinPVZ4ZIlWNVh355dpv/Q/5WoBI=";
    };
    PICOLIBC = fetchFromGitHub {
      owner = "espressif";
      repo = "picolibc";
      tag = "esp-1.8.10_${release}";
      hash = "sha256-pjH6cKaa9O/ra6XMbE65warcjeWEpGHTEIcmtNbCpcg=";
    };
  };

  # Released tarballs of the companion libraries, under the names
  # crosstool-NG looks for in its local tarballs directory.
  tarballs = [
    (fetchurl {
      url = "mirror://gnu/gmp/gmp-6.3.0.tar.xz";
      hash = "sha256-o8K4AgG4nmhhb0rTC8Zq7kknw85Q4zkpyoGdXENTiJg=";
    })
    (fetchurl {
      url = "mirror://gnu/mpfr/mpfr-4.2.1.tar.xz";
      hash = "sha256-J3gHNTpnJpeJlpRa8T5Sgp46vXqaW3+yeTiU4Y8fy7I=";
    })
    (fetchurl {
      url = "https://libisl.sourceforge.io/isl-0.26.tar.xz";
      hash = "sha256-oLXLBtJPn6nne1X6u+mjyUozYZA0XCVV+ZFbs46XZQQ=";
    })
    (fetchurl {
      url = "mirror://gnu/mpc/mpc-1.3.1.tar.gz";
      hash = "sha256-q2QkkvXPiCt0qgy3MM1BCoHtzb7IlRg86TDnBsHHWbg=";
    })
    (fetchurl {
      url = "https://github.com/madler/zlib/releases/download/v1.3.1/zlib-1.3.1.tar.xz";
      hash = "sha256-OO+WuN/lENQnB9nHgYd5FHklQRM+GHCEFGO/pz+IPjI=";
    })
    (fetchurl {
      url = "https://github.com/facebook/zstd/releases/download/v1.5.6/zstd-1.5.6.tar.gz";
      hash = "sha256-jCngbPQqrMHq/EB3ri7Gxvy5amJhV+BZPV6Co0/UA8E=";
    })
  ];
in
  stdenv.mkDerivation (finalAttrs: {
    pname = target;
    version = "esp-15.2.0_${release}";

    dontUnpack = true;

    nativeBuildInputs = [
      crosstool-ng-xtensa
      autoconf
      automake
      bison
      file
      flex
      gawk
      gnum4
      help2man
      libtool
      makeWrapper
      meson
      ncurses
      ninja
      perl
      python3
      rsync
      texinfo
      unzip
      which
    ];

    hardeningDisable = ["all"];

    configurePhase = ''
      export HOME=$TMPDIR
      # crosstool-NG refuses to run with these set.
      unset LD_LIBRARY_PATH CC CXX

      runHook preConfigure

      mkdir -p $TMPDIR/tarballs $TMPDIR/src
      ${lib.concatMapStrings (t: ''
          ln -s ${t} $TMPDIR/tarballs/${t.name}
        '')
        tarballs}

      # crosstool-NG copies custom sources with `cp -a` and builds in them,
      # so give it writable copies.
      ${lib.concatStrings (lib.mapAttrsToList (sym: src: ''
          cp -r ${src} $TMPDIR/src/${sym}
        '')
        forks)}
      chmod -R u+w $TMPDIR/src

      mkdir work
      cd work
      ct-ng ${target}
      sed -i -E 's/^CT_(${lib.concatStringsSep "|" (lib.attrNames forks)})_SRC_DEVEL=y/CT_\1_SRC_CUSTOM=y/' .config
      cat >> .config <<EOF
      ${lib.concatStrings (lib.mapAttrsToList (sym: _: ''
          CT_${sym}_CUSTOM_LOCATION="$TMPDIR/src/${sym}"
        '')
        forks)}
      CT_PREFIX_DIR="$out"
      # CT_PREFIX_DIR_RO is not set
      CT_LOCAL_TARBALLS_DIR="$TMPDIR/tarballs"
      CT_FORBID_DOWNLOAD=y
      # CT_LOG_PROGRESS_BAR is not set
      # GMP 6.3.0's configure fails under C23, the default since GCC 15, and
      # GCC 15.2's libcody header breaks on C++20 char8_t literals, the
      # default since GCC 16. crosstool-NG also passes the build CXXFLAGS to
      # the host compiler's build.
      CT_EXTRA_CFLAGS_FOR_BUILD="-std=gnu17"
      CT_EXTRA_CFLAGS_FOR_HOST="-std=gnu17"
      CT_EXTRA_CXXFLAGS_FOR_BUILD="-fno-char8_t"
      ${extraConfig}
      EOF
      ct-ng olddefconfig

      runHook postConfigure
    '';

    buildPhase = ''
      runHook preBuild
      ct-ng build.$NIX_BUILD_CORES
      runHook postBuild
    '';

    # crosstool-NG installs straight into $out.
    installPhase = ''
      runHook preInstall
      rm -f $out/build.log.bz2
      runHook postInstall
    '';

    inherit preConfigure postInstall;

    passthru.tests =
      lib.mapAttrs (
        name: {
          prefix,
          flags,
        }:
          runCommand "${target}-${name}-smoke-test" {
            nativeBuildInputs = [finalAttrs.finalPackage];
          } ''
            cat > hello.c <<'EOF'
            #include <stdio.h>
            int main(void) { printf("hello\n"); return 0; }
            EOF
            cat > hello.cpp <<'EOF'
            #include <string>
            #include <vector>
            int main() { std::vector<std::string> v{"hello"}; return v.size() - 1; }
            EOF
            ${prefix}-gcc --version
            ${prefix}-gcc ${flags} --specs=nosys.specs hello.c -o hello-c.elf
            ${prefix}-g++ ${flags} --specs=nosys.specs hello.cpp -o hello-cpp.elf
            for elf in hello-c.elf hello-cpp.elf; do
              ${target}-readelf -h $elf | tee /dev/stderr | grep -q 'Machine: *${machine}'
            done
            touch $out
          ''
      )
      smokeTests;

    meta = {
      description = "Espressif GCC cross toolchain for ${target}";
      homepage = "https://github.com/espressif/crosstool-NG";
      license = with lib.licenses; [gpl3Plus lgpl21Plus bsd3];
      platforms = lib.platforms.linux;
      mainProgram = "${target}-gcc";
    };
  })
