# Nevalyx

A containerized pentesting environment built around my own workflow — tools compiled and optimized for the hardware it runs on.

## What's inside

Recon, Active Directory/Kerberos tooling, credential harvesting, web app testing, GPU-accelerated password cracking, pivoting.

## Keeping Tools Updated

You don't have to wait for a new Docker image release just to get fresh tools! Simply run the `update-toolkit` command from anywhere inside the container to instantly pull and install the latest versions of almost all integrated tools directly from their upstream sources.

## Build

Review the Dockerfile and adjust it for your own setup before building — paths, GPU passthrough, and tool choices are tuned for mine.

```bash
sudo podman build -t nevalyx .
```

## Pull (portable)

Don't want to build locally? Pull the prebuilt image instead:

```bash
podman pull docker.io/enfilade0x/nevalyx:latest
podman tag docker.io/enfilade0x/nevalyx:latest nevalyx
```

Built for `x86-64-v3`, so it runs on effectively any CPU from the last decade (Haswell/Zen or newer) — but it's slower than a local build since it can't use instructions specific to your exact CPU. Build it yourself for full performance. The tag command above means the `podman run` commands below work the same either way.

## GPU passthrough (NVIDIA)

`--device nvidia.com/gpu=all` in the run commands below requires CDI to be set up on the host first. Without it, Podman can't resolve the device and the container fails to start.

Install nvidia-container-toolkit and generate the CDI config:

```bash
# Arch/CachyOS
paru -S nvidia-container-toolkit

# generate CDI spec
sudo nvidia-ctk cdi generate --output=/etc/cdi/nvidia.yaml

# verify
nvidia-ctk cdi list
# should show nvidia.com/gpu=0
```

Do this once on the host. After that, `--device nvidia.com/gpu=all` works on every `podman run` and correctly passes through the full VRAM and CUDA libraries — no toolkit install needed inside the container.

## Run

Rootful:
```bash
sudo podman run --rm -it --net=host --device nvidia.com/gpu=all nevalyx
```

Rootless (no sudo):
```bash
podman run --rm -it --net=host --device nvidia.com/gpu=all nevalyx
```

`--net=host` because Responder, mitm6, and ARP-based tooling need the real network segment, not an isolated bridge. Rootless is the safer default — drop to rootful only if something specific breaks under user namespace mapping.

GUI tools (X11 + Wayland):
```bash
sudo podman run -it --name nevalyx \
    --hostname nevalyx \
    --privileged \
    --device /dev/net/tun \
    --device nvidia.com/gpu=all \
    --ipc host \
    --init \
    --dns 9.9.9.9 \
    -v /tmp/.X11-unix:/tmp/.X11-unix:ro \
    -v "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY:/tmp/$WAYLAND_DISPLAY:ro" \
    -e TERM=$TERM \
    -e COLORTERM=truecolor \
    -e NVIDIA_VISIBLE_DEVICES=all \
    -e NVIDIA_DRIVER_CAPABILITIES=compute,utility,graphics,display \
    -e DISPLAY=$DISPLAY \
    -e WAYLAND_DISPLAY=$WAYLAND_DISPLAY \
    -e XDG_RUNTIME_DIR=/tmp \
    -e GDK_BACKEND="wayland,x11" \
    -e QT_QPA_PLATFORM="wayland;xcb" \
    -e LD_LIBRARY_PATH=/usr/local/cuda/lib64:/usr/lib \
    nevalyx
```

On bspwm/X11, drop the `-v .../$WAYLAND_DISPLAY...` line and `-e WAYLAND_DISPLAY=` — `$WAYLAND_DISPLAY` is unset there, so that mount path is malformed. No `--rm` here, so this is a persistent named container: `podman start -ai nevalyx` to resume it, `podman rm nevalyx` first if you want a clean one.
