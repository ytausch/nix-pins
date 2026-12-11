{
  description = "nix-darwin/nix-darwin, pinned after a 7-day cooldown";

  inputs = {
    # Not cooled down: only there for nix-darwin to follow. Consumers replace it
    # with their own (`nix-darwin.inputs.nixpkgs.follows`).
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    # master goes with nixpkgs-unstable. A consumer on a stable channel would
    # need a pin of the matching release branch.
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # Re-exported, so that consumers use this flake like nix-darwin itself.
  outputs = { nix-darwin, ... }: nix-darwin.outputs;
}
