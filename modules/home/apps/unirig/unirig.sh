# unirig: give a 3D model a skeleton and skinning weights, so it can be
# animated (in Blender, or exported to Roblox Studio as a rigged mesh).
#
#   unirig <model.glb|.fbx|.obj|.vrm> [output.glb]
#   default output: <name>_rigged.glb next to the model
#   UNIRIG_SEED=<n> tries a different skeleton.
#
# Runs UniRig (VAST-AI-Research, MIT) in Podman on the NVIDIA GPU (8 GB of
# video memory is enough). The first run builds the container (~10 GB, about
# 15 minutes) and downloads the model weights (~5 GB, kept in the Podman
# volume "unirig-cache").
#
# Environment: CONTEXT (build context: Containerfile + pinned source),
# BASE (pinned PyTorch image), TAG (image tag).

if [ $# -lt 1 ] || [ "$1" = -h ] || [ "$1" = --help ]; then
  sed -n '4,7p' "$0" | sed 's/^# \{0,1\}//' >&2
  exit 2
fi
input=$(realpath "$1")
[ -f "$input" ] || { echo "unirig: $1 is not a file" >&2; exit 2; }
case "${input,,}" in
  *.glb | *.fbx | *.obj | *.vrm) ;;
  *) echo "unirig: needs a .glb, .fbx, .obj or .vrm model" >&2; exit 2 ;;
esac
name=$(basename "$input")
output=$(realpath -m "${2:-$(dirname "$input")/${name%.*}_rigged.glb}")
mkdir -p "$(dirname "$output")"

image="localhost/unirig:$TAG"
if ! podman image exists "$image"; then
  echo "unirig: building the container once (~10 GB, about 15 minutes)..." >&2
  podman build --quiet --build-arg BASE="$BASE" --tag "$image" "$CONTEXT" >&2
fi

echo "unirig: rigging $name (skeleton, then skinning, then merge)..." >&2
# The skinning step renders with EGL: the NVIDIA EGL driver is announced to
# the container through the host's glvnd file. The model is copied inside
# because UniRig writes working files next to its input.
exec podman run --rm --device nvidia.com/gpu=all \
  --volume /run/opengl-driver/share/glvnd/egl_vendor.d/10_nvidia.json:/usr/share/glvnd/egl_vendor.d/10_nvidia.json:ro \
  --volume unirig-cache:/cache \
  --volume "$(dirname "$input"):/in:ro" \
  --volume "$(dirname "$output"):/out" \
  --env NAME="$name" --env OUT="/out/$(basename "$output")" \
  --env SEED="${UNIRIG_SEED:-12345}" \
  "$image" bash -c '
    set -euo pipefail
    mkdir -p /tmp/work && cp "/in/$NAME" /tmp/work/
    IN="/tmp/work/$NAME"
    cd /opt/unirig
    bash launch/inference/generate_skeleton.sh --input "$IN" --output /tmp/skeleton.fbx --seed "$SEED"
    bash launch/inference/generate_skin.sh --input /tmp/skeleton.fbx --output /tmp/skin.fbx
    bash launch/inference/merge.sh --source /tmp/skin.fbx --target "$IN" --output "$OUT"
    echo "unirig: wrote ${OUT#/out/}" >&2
  '
