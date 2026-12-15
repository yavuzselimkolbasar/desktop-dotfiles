# Checks a Rojo project without opening Studio: types (luau-lsp with
# Roblox's API), lint (selene) and formatting (StyLua). One command, short
# output, a non-zero exit code on problems, so AI agents and git hooks can
# run it after every change.
#
#   roblox-check [--fix] [project folder]   (default: the current folder or above)
#
# --fix formats the code with StyLua instead of only reporting it.
#
# Environment: DEFS (Roblox type definitions).

fix=0
if [ "${1:-}" = "--fix" ]; then
  fix=1
  shift
fi

dir=$(realpath "${1:-.}")
while [ ! -e "$dir/default.project.json" ]; do
  if [ "$dir" = / ]; then
    echo "roblox-check: no default.project.json here or above" >&2
    exit 2
  fi
  dir=$(dirname "$dir")
done
cd "$dir" || exit 2

# What to check: the folders default.project.json maps into the game.
mapfile -t paths < <(jq -r '.. | objects | ."$path"? // empty' default.project.json | sort -u)
existing=()
for p in "${paths[@]}"; do
  [ -e "$p" ] && existing+=("$p")
done
if [ "${#existing[@]}" -eq 0 ]; then
  echo "roblox-check: default.project.json maps no existing folders" >&2
  exit 2
fi

status=0
step() {
  printf '== %s\n' "$1"
  shift
  if ! "$@"; then
    status=1
  fi
}

# luau-lsp needs Rojo's map of files to instances to follow require().
rojo sourcemap default.project.json --output sourcemap.json >/dev/null

step "types (luau-lsp)" luau-lsp analyze \
  --platform=roblox \
  --sourcemap=sourcemap.json \
  --definitions=@roblox="$DEFS" \
  --no-strict-dm-types \
  "${existing[@]}"
step "lint (selene)" selene --display-style=quiet "${existing[@]}"
if [ "$fix" = 1 ]; then
  step "format (stylua, fixing)" stylua "${existing[@]}"
else
  step "format (stylua --check)" stylua --check "${existing[@]}"
fi

if [ "$status" = 0 ]; then
  echo "roblox-check: all good"
else
  echo "roblox-check: problems found" >&2
fi
exit "$status"
