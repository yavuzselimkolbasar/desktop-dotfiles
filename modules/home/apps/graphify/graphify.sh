# graphify: a queryable knowledge graph of a codebase, so agents ask the graph
# instead of grepping files. Runs the pinned graphify CLI in Podman, offline
# (code is parsed locally with tree-sitter; no LLM, no network).
#
#   graphify update .                  build / refresh graphify-out/ for this folder
#   graphify query "how do coins work"  answer from the graph
#   graphify path "A" "B" | explain "X" | affected "X"
#
# Sees the current folder, plus the targets of folder links inside it (e.g. a
# project's notes/ link) read-only. The first run builds the image (~1 min).
#
# Environment: CONTEXT (build context), TAG (image tag).

image="localhost/graphify:$TAG"
if ! podman image exists "$image"; then
  echo "graphify: building the container once..." >&2
  podman build --quiet --tag "$image" "$CONTEXT" >&2
fi

here=$(pwd -P)
mounts=(--volume "$here:$here")
for link in "$here"/*; do
  if [ -L "$link" ] && [ -d "$link" ]; then
    target=$(realpath "$link")
    case "$target" in "$here"/*) ;; *) mounts+=(--volume "$target:$target:ro") ;; esac
  fi
done

tty=()
[ -t 0 ] && [ -t 1 ] && tty=(--tty --interactive)

exec podman run --rm "${tty[@]}" --network=none --userns=keep-id --user "$(id -u):$(id -g)" \
  --env HOME=/tmp "${mounts[@]}" --workdir "$here" "$image" "$@"
