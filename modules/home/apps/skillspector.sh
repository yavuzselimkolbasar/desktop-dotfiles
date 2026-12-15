# skillspector: scan an agent skill (Claude Code, Codex, Gemini, MCP) for
# security problems before installing it, with NVIDIA SkillSpector.
#
#   skillspector <folder | file | git URL> [skillspector scan options]
#   e.g. skillspector https://github.com/someone/some-skill
#        skillspector ./my-skill --format json --output report.json
#
# Runs in Podman (its native YARA wheels don't run on NixOS), built once from
# the pinned source, without network and read-only: static analysis only, no
# LLM stage, so nothing about the skill leaves the PC. A git URL is cloned
# here first (shallow, into a temporary folder).
#
# Environment: SRC (SkillSpector source), REV (its commit, the image tag).

if [ $# -lt 1 ] || [ "$1" = -h ] || [ "$1" = --help ]; then
  sed -n '3,6p' "$0" | sed 's/^# \{0,1\}//' >&2
  exit 2
fi
target=$1
shift

image="localhost/skillspector:$REV"
if ! podman image exists "$image"; then
  echo "skillspector: building the scanner once (a few minutes)..." >&2
  podman build --quiet --tag "$image" "$SRC" >&2
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

case "$target" in
  http://* | https://* | git@*)
    git clone --quiet --depth 1 -- "$target" "$work/skill"
    echo "skillspector: scanning $(git -C "$work/skill" rev-parse HEAD) of $target" >&2
    target="$work/skill"
    ;;
esac
if [ ! -e "$target" ]; then
  echo "skillspector: $target doesn't exist" >&2
  exit 2
fi
target=$(realpath "$target")

# A report written with --output lands in the current folder.
name=$(basename "$target")
mount="/scan/$name"
exec podman run --rm --network=none --userns=keep-id --user "$(id -u):$(id -g)" \
  --volume "$target:$mount:ro" \
  --volume "$PWD:/out" --workdir /out \
  "$image" scan "$mount" --no-llm "$@"
