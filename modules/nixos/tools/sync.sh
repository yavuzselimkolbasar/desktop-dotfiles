# dots-sync (as root)
# Brings the configuration in $FLAKE (/etc/nixos) up to date with its git
# repository ($REPO, branch $BRANCH), keeping this machine's own folder,
# hosts/$HOST, exactly as it is. Run by `dots update` and the weekly update.
#
# The state before each update is kept on the branch "before-update". To go
# back: sudo git -C /etc/nixos reset --hard before-update

say() { printf '%s\n' "$*" >&2; }

cd "$FLAKE" || exit 1

if [ ! -d "hosts/$HOST" ]; then
  say "hosts/$HOST is missing in $FLAKE: not updating the configuration."
  exit 1
fi

commit() {
  git add -A
  git -c user.name=dots -c user.email=dots@localhost commit --quiet --no-verify -m "$1" >/dev/null || true
}

say "Fetching the configuration from $REPO ($BRANCH)..."
git fetch --quiet --depth=1 "$REPO" "$BRANCH"
upstream=$(git rev-parse FETCH_HEAD)

# Edits made here (dots edit, the lock file) are committed first, so nothing
# is lost and "before-update" holds all of it.
commit "Changes made on $HOST"

if [ "$(git config --get dots.upstream || true)" = "$upstream" ]; then
  say "The configuration is already up to date (${upstream:0:7})."
  exit 0
fi

git branch --force before-update HEAD

keep=$(mktemp -d)
trap 'rm -rf "$keep"' EXIT
cp -a "hosts/$HOST" "$keep/"

git reset --quiet --hard "$upstream"
rm -rf "hosts/$HOST"
cp -a "$keep/$HOST" hosts/
commit "This machine: $HOST"
git config dots.upstream "$upstream"

say "Configuration updated to ${upstream:0:7}. The previous one is on the branch before-update."
