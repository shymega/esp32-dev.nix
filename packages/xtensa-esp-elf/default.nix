{
  pkgs,
  perSystem,
  ...
}:
pkgs.callPackage ./package.nix {inherit (perSystem.self) crosstool-ng-xtensa;}
