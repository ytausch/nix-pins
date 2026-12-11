{
  description = "nix-community/home-manager, pinned after a 7-day cooldown";

  inputs = {
    # Not cooled down: only there for home-manager to follow. Consumers replace it
    # with their own (`home-manager.inputs.nixpkgs.follows`).
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    # master goes with nixpkgs-unstable. A consumer on a stable channel would
    # need a pin of the matching release branch.
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # Re-exported, so that consumers use this flake like home-manager itself.
  outputs = { home-manager, ... }: home-manager.outputs;
}
