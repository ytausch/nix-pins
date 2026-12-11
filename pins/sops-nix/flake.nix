{
  description = "Mic92/sops-nix, pinned after a 7-day cooldown";

  inputs = {
    # Not cooled down: only there for sops-nix to follow. Consumers replace it
    # with their own (`sops-nix.inputs.nixpkgs.follows`).
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # Re-exported, so that consumers use this flake like sops-nix itself.
  outputs = { sops-nix, ... }: sops-nix.outputs;
}
