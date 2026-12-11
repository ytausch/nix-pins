{
  description = "nix-community/disko, pinned after a 7-day cooldown";

  inputs = {
    # Not cooled down: only there for disko to follow. Consumers replace it
    # with their own (`disko.inputs.nixpkgs.follows`).
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # Re-exported, so that consumers use this flake like disko itself.
  outputs = { disko, ... }: disko.outputs;
}
