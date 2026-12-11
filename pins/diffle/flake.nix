{
  description = "moritzwilksch/diffle, pinned after a 7-day cooldown";

  inputs = {
    # Not cooled down: only there for diffle to follow. Consumers replace it
    # with their own (`diffle.inputs.nixpkgs.follows`).
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    diffle = {
      url = "github:moritzwilksch/diffle";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # Re-exported, so that consumers use this flake like diffle itself.
  outputs = { diffle, ... }: diffle.outputs;
}
