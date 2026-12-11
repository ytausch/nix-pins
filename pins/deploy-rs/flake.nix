{
  description = "serokell/deploy-rs, pinned after a 7-day cooldown";

  inputs = {
    # Not cooled down: only there for deploy-rs to follow. Consumers replace it
    # with their own (`deploy-rs.inputs.nixpkgs.follows`).
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # Re-exported, so that consumers use this flake like deploy-rs itself.
  outputs = { deploy-rs, ... }: deploy-rs.outputs;
}
