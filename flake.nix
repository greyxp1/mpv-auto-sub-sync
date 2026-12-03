{
  description = "Automatic subtitle synchronization for mpv using ffsubsync";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = {nixpkgs, ...}: let
    package = pkgs: pkgs.callPackage ./package.nix {};
  in {
    packages = nixpkgs.lib.genAttrs ["x86_64-linux" "aarch64-linux"] (system: rec {
      mpv-auto-sub-sync = package nixpkgs.legacyPackages.${system};
      default = mpv-auto-sub-sync;
    });
    overlays.default = final: _: {mpv-auto-sub-sync = package final;};
  };
}
