{
  lib,
  pkgs,
  nix-update-script,
  stdenv,
  writeShellScriptBin,
  fetchFromGitHub,
  ...
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "crosstool-ng-xtensa";
  version = "esp-15.2.0_20250929";

  src = fetchFromGitHub {
    owner = "espressif";
    repo = "crosstool-ng";
    tag = finalAttrs.version;
    hash = "sha256-JMFkhZGVoeZdSryFFYzzM3p+13nRhP0PQrG3ZPF0Nmo=";
  };

  nativeBuildInputs = with pkgs; [
    autoconf
    automake
    coreutils
    curl
    gcc
    git
    python3
  ];

  buildInputs = with pkgs; [
    aria2
    bison
    cvs
    file
    flex
    gperf
    help2man
    libtool
    ncurses
    texinfo
    unzip
    wget
    which
  ];

  configurePhase = ''
    substituteInPlace configure.ac \
      --replace-fail "m4_esyscmd_s([maintainer/git-version-gen .tarball-version])" "${finalAttrs.version}"
    patchShebangs bootstrap
    ./bootstrap
    ./configure --disable-static --prefix=$out
  '';

  buildPhase = ''
    make
  '';

  installPhase = ''
    make install
  '';

  passthru.updateScript = nix-update-script {};

  meta.mainProgram = "ct-ng";
})
