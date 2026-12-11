# Moves each pinned flake input to the newest commit pushed to its branch at
# least COOLDOWN_DAYS ago, and only ever forward. Inputs listed in
# RELEASE_INPUTS stop at the newest release up to that commit instead.
#
# Every directory in pins/ is one pin: a flake whose GitHub inputs (except
# nixpkgs) move forward together. Run from the repository root.
#
# Usage: update [PIN...]   (default: every pin in pins/)
#
# Environment:
#   COOLDOWN_DAYS  minimum age of a push in days (default 7, 0 for urgent updates)
#   DRY_RUN        if non-empty, only print what would change
#   SUMMARY_FILE   if set, append a Markdown summary of the changes to this file
#   GH_TOKEN       GitHub token for the API (gh's own login works locally)
#   SELECT_JQ      path to select.jq (set by the flake)
#   RELEASE_INPUTS inputs that follow releases, space-separated (set by the flake)

cooldown_days=${COOLDOWN_DAYS:-7}
cutoff=$(date -u -d "-${cooldown_days} days" +%Y-%m-%dT%H:%M:%SZ)

# Direct inputs from GitHub that follow a branch. nixpkgs is excluded: it only
# exists so that the pinned flakes have one to follow, and consumers replace it.
# shellcheck disable=SC2016 # $nodes is a jq variable, not a shell one
pinnable='
  .nodes as $nodes
  | $nodes.root.inputs
  | to_entries[]
  | select(.key != "nixpkgs" and (.value | type) == "string")
  | select($nodes[.value].original | .type == "github" and (has("rev") | not))
  | .key'

if (($# > 0)); then
  pins=("$@")
else
  pins=()
  for dir in pins/*/; do
    dir=${dir%/}
    pins+=("${dir#pins/}")
  done
fi

read -ra release_inputs <<<"${RELEASE_INPUTS:-}"

follows_releases() {
  local input
  for input in "${release_inputs[@]}"; do
    [[ $input == "$1" ]] && return 0
  done
  return 1
}

# A message that stands out on the workflow run's page, not only in its log.
warn() {
  if [[ -n ${GITHUB_ACTIONS:-} ]]; then
    echo "::warning title=nix-pins::$1" >&2
  else
    echo "warning: $1" >&2
  fi
}

# Whether commit $2 equals or descends from commit $1.
is_ancestor() {
  local status
  status=$(gh api "repos/$repo/compare/$1...$2" --jq .status)
  [[ $status == ahead || $status == identical ]]
}

# The newest release whose commit equals or precedes commit $1, as
# "<commit> <tag>", or nothing. Every release is considered, not only the
# latest: otherwise a project that releases more often than the cooldown is
# long would never have a release old enough. A release tagged on a commit
# that never reached the branch has no push time to go by; it is skipped with
# a warning, because it is newer than whatever gets pinned instead.
newest_release() {
  local tags tag commit status
  # Fail rather than skip a release when the API does: errexit doesn't reach
  # into the command substitution this runs in.
  tags=$(gh api "repos/$repo/releases?per_page=100" \
    --jq '.[] | select((.draft or .prerelease) | not) | .tag_name') || return 1
  for tag in $tags; do
    commit=$(gh api "repos/$repo/commits/refs/tags/$tag" --jq .sha) || return 1
    status=$(gh api "repos/$repo/compare/$commit...$1" --jq .status) || return 1
    case $status in
    ahead | identical)
      echo "$commit $tag"
      return
      ;;
    diverged) warn "$label: release $tag is not on $branch, so it can't be pinned automatically" ;;
    esac
  done
}

echo "Cooldown: $cooldown_days days (pushes at or before $cutoff)" >&2
changes=()
for pin in "${pins[@]}"; do
  lock="pins/$pin/flake.lock"
  if [[ ! -f $lock ]]; then
    echo "$pin: no such pin" >&2
    exit 1
  fi
  mapfile -t names < <(jq -r "$pinnable" "$lock")
  for name in "${names[@]}"; do
    # Names the input by its pin, and by itself only if they differ.
    label=$pin
    [[ $name == "$pin" ]] || label="$pin/$name"
    node=$(jq -r --arg name "$name" '.nodes.root.inputs[$name]' "$lock")
    repo=$(jq -r --arg node "$node" '.nodes[$node].original | "\(.owner)/\(.repo)"' "$lock")
    branch=$(jq -r --arg node "$node" '.nodes[$node].original.ref // empty' "$lock")
    locked=$(jq -r --arg node "$node" '.nodes[$node].locked.rev' "$lock")
    if [[ -z $branch ]]; then
      branch=$(gh api "repos/$repo" --jq .default_branch)
    fi

    found=$(gh api --paginate --slurp "repos/$repo/activity?ref=refs/heads/$branch&per_page=100" |
      jq -r --arg cutoff "$cutoff" -f "$SELECT_JQ")
    if [[ -z $found ]]; then
      echo "$label: no push to $branch before the cutoff" >&2
      continue
    fi
    read -r rev pushed_at <<<"$found"
    what="pushed to $branch $pushed_at"

    if ! follows_releases "$name" && [[ $rev == "$locked" ]]; then
      echo "$label: up to date" >&2
      continue
    fi
    # A force push may have removed the commit from the branch since.
    if ! is_ancestor "$rev" "$branch"; then
      echo "$label: ${rev:0:9} is no longer on $branch, skipping" >&2
      continue
    fi
    if follows_releases "$name"; then
      # A release counts once its commit has been on the branch for the
      # cooldown, i.e. is part of the push found above. GitHub records no
      # history for tags, so the age of the tag itself can't be checked.
      release=$(newest_release "$rev")
      if [[ -z $release ]]; then
        echo "$label: no release on $branch before the cutoff" >&2
        continue
      fi
      read -r rev tag <<<"$release"
      what="release $tag, on $branch by $pushed_at"
      if [[ $rev == "$locked" ]]; then
        echo "$label: up to date ($tag)" >&2
        continue
      fi
    fi
    # Never move backwards, e.g. after an urgent update with a cooldown of 0.
    if ! is_ancestor "$locked" "$rev"; then
      echo "$label: ${rev:0:9} doesn't descend from ${locked:0:9}, skipping" >&2
      continue
    fi

    echo "$label: ${locked:0:9} -> ${rev:0:9} ($what)" >&2
    changes+=("- $label: [\`${locked:0:9}\` → \`${rev:0:9}\`](https://github.com/$repo/compare/$locked...$rev), $what")
    if [[ -z ${DRY_RUN:-} ]]; then
      nix flake lock "./pins/$pin" --override-input "$name" "github:$repo/$rev"
    fi
  done
done

if ((${#changes[@]} == 0)); then
  echo "Nothing to update" >&2
elif [[ -n ${SUMMARY_FILE:-} ]]; then
  {
    echo "Cooldown: $cooldown_days days"
    echo
    printf '%s\n' "${changes[@]}"
  } >>"$SUMMARY_FILE"
fi
