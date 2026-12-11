{
  description = "uv2nix and the pyproject-nix flakes it needs, pinned after a 7-day cooldown";

  inputs = {
    # Not cooled down: only there for the flakes below to follow. Consumers
    # replace it with their own (`uv2nix.inputs.nixpkgs.follows`).
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    # One pin, because uv2nix and pyproject-build-systems have to use the
    # same pyproject-nix. Consumers take them from here:
    # `pyproject-nix.follows = "uv2nix/pyproject-nix"`.
    pyproject-nix = {
      url = "github:pyproject-nix/pyproject.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    uv2nix = {
      url = "github:pyproject-nix/uv2nix";
      inputs.pyproject-nix.follows = "pyproject-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    pyproject-build-systems = {
      url = "github:pyproject-nix/build-system-pkgs";
      inputs.pyproject-nix.follows = "pyproject-nix";
      inputs.uv2nix.follows = "uv2nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # Re-exported, so that consumers use this flake like uv2nix itself.
  outputs = { uv2nix, ... }: uv2nix.outputs;
}
