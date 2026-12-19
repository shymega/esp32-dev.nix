{
  nixConfig = {
    substituters = [
      "https://esp32-dev-nix.cachix.org?priority=10"
      "https://cache.nixos.org?priority=15"
    ];
    trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "esp32-dev-nix.cachix.org-1:m6Jnzg6P2tl5KwKhKUByqq0NGr9E6htFmxijgI1Es2U="
    ];
  };
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=release-25.05";
    unstable.url = "github:nixos/nixpkgs?ref=nixpkgs-unstable";
    blueprint = {
      url = "github:numtide/blueprint";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flake-utils.url = "github:numtide/flake-utils";
    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    crane.url = "github:ipetkov/crane";
  };
  outputs = inputs:
    inputs.blueprint {
      inherit inputs;
      systems = ["x86_64-linux"];
      nixpkgs.overlays = [inputs.fenix.overlays.default];
      # esptool (for esp-idf) needs ecdsa, flagged for CVE-2024-23342 (signing timing side channel, no upstream fix).
      nixpkgs.config.permittedInsecurePackages = ["python3.12-ecdsa-0.19.1"];
    };
}
