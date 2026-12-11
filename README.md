# nix-pins

Third-party Nix flakes I trust after a cooldown.

Each flake here is pinned to the newest commit that was pushed to its branch **at least 7 days
ago**. A compromised or broken commit upstream thereby has a week to be noticed before it reaches
anything that follows these pins.

Each pin is its own flake in [`pins/`](pins), so a consumer only locks the pins it uses.

| Pin                                 | Upstream                                                                                                            |
| ----------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| [`deploy-rs`](pins/deploy-rs)       | [serokell/deploy-rs](https://github.com/serokell/deploy-rs)                                                         |
| [`diffle`](pins/diffle)             | [moritzwilksch/diffle](https://github.com/moritzwilksch/diffle)                                                     |
| [`disko`](pins/disko)               | [nix-community/disko](https://github.com/nix-community/disko) (releases)                                            |
| [`home-manager`](pins/home-manager) | [nix-community/home-manager](https://github.com/nix-community/home-manager) (master, for nixpkgs-unstable)          |
| [`nix-darwin`](pins/nix-darwin)     | [nix-darwin/nix-darwin](https://github.com/nix-darwin/nix-darwin) (master, for nixpkgs-unstable)                    |
| [`sops-nix`](pins/sops-nix)         | [Mic92/sops-nix](https://github.com/Mic92/sops-nix)                                                                 |
| [`uv2nix`](pins/uv2nix)             | [pyproject-nix/uv2nix](https://github.com/pyproject-nix/uv2nix), with `pyproject-nix` and `pyproject-build-systems` |

## How the cooldown works

- **Age is push time, not commit date.** A commit's date is set by its author and can be
  backdated. The age used here is when GitHub recorded the push that put the commit on the branch
  ([repository activity API](https://docs.github.com/en/rest/repos/repos#list-repository-activities)).
- **Only forward.** A pin only moves to a commit that is still on its branch and descends from
  the current pin.
- **Releases instead of the branch tip.** An input listed in `releaseInputs` in
  [`flake.nix`](flake.nix) is pinned to the newest release whose commit has been on the branch
  for the cooldown. All releases are considered, not only the latest, so a project that releases
  more often than every 7 days still moves forward. GitHub keeps no history for tags, so a
  release tagged on a commit that never reached the branch can't be aged. It is skipped, with a
  warning on the workflow run, and has to be pinned by hand.
- **Daily.** [`update.yml`](.github/workflows/update.yml) runs `nix run .#update` every morning
  and commits the new lock files to `main`.
- **Urgent updates.** Run the workflow manually with a cooldown of 0, optionally for selected
  pins only.

Locally:

```sh
DRY_RUN=1 nix run .#update          # show what would change
COOLDOWN_DAYS=0 nix run .#update uv2nix
```

## Using the pins

A pin re-exports its flake's outputs. Declare it like the upstream flake, with the pin's `dir`,
and give it your own nixpkgs:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    disko = {
      url = "github:ytausch/nix-pins?dir=pins/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
}
```

`nix flake update disko` then picks up whatever has passed the cooldown for disko.

Flakes that have to agree on a shared input are one pin and move together. The pin re-exports its
main flake; take the others from it:

```nix
{
  inputs = {
    uv2nix = {
      url = "github:ytausch/nix-pins?dir=pins/uv2nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    pyproject-nix.follows = "uv2nix/pyproject-nix";
    pyproject-build-systems.follows = "uv2nix/pyproject-build-systems";
  };
}
```

Only the outputs are re-exported, not the source: `inputs.disko.outPath` is the pin's directory in
this repository. To read files from the upstream source, follow the input inside the pin instead
(`disko-src.follows = "disko/disko"`).

## Why nixpkgs isn't here

nixpkgs is a monorepo: a pin covers all packages at once, so a security fix can't be taken
without every other commit before it. On a stable channel, changes are reviewed backports and
only reach the channel after Hydra has built them, and a large share of them are security fixes.
A cooldown would mostly delay those. The `nixpkgs` input of each pin only exists so that the
pinned flakes have one to follow; consumers replace it with their own.

## Adding a flake

Add a directory in [`pins/`](pins) with a `flake.nix` like the existing ones: a placeholder
`nixpkgs`, the flake as an input following it, and its outputs re-exported. Flakes that have to
share an input go into one pin. Lock it to a commit that has already passed the cooldown (the
update app never moves a pin backwards), e.g.
`nix flake lock ./pins/<pin> --override-input <input> github:<owner>/<repo>/<rev>`. Inputs from
GitHub that follow a branch are picked up by the update app automatically.
