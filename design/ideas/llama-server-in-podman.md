# llama-server in podman, and apt's on NVIDIA

Apt's llama.cpp is 8681, and 26.04 keeps it for its life; upstream's container image is far
newer, and podman sandboxes it (owner, 2026-12-21). NVIDIA is the snag: its driver reaches a
container only through CDI, whose `nvidia-ctk` 26.04 ships only in `-proposed` (`R_podman_gpu`).
Mounting the driver's libraries by hand redoes `nvidia-ctk` and breaks at each driver upgrade;
Mesa's NVK needs nouveau, not NVIDIA's driver.

## The plan (owner, 2026-12-21)

What the doctor wants, by the config and the machine:

- **a. A `[[server]]` with a `url`:** asked for its models, as `Doctor#served` does already;
  neither podman nor `llama-server` is needed.
- **b. No `url`, no NVIDIA driver loaded** (AMD, Intel, or the processor alone): Puri runs
  ggml-org's `server-vulkan` image in podman. The doctor asks for `sudo apt install podman`, then
  to pull the image.
- **c. No `url`, NVIDIA's driver loaded:** Puri runs a `llama-server` the user installs, apt's
  (`sudo apt install llama.cpp-tools libggml0-backend-vulkan`) or a CUDA build of their own:
  whichever is on `PATH`. Puri still runs it, as `D_embedded` has it. CDI isn't the doctor's
  business: whoever sets it up runs the container and gives Puri its `url`, which is (a);
  `models.html` can carry the recipe.

Dictation likewise: a `[dictation]` with a `url` needs no `whisper-cli`.

Decided too (owner, 2026-12-21):

- **`--network host`:** `--host 127.0.0.1` inside a container of its own network is the
  container's loopback; sharing the host's keeps llama-server's arguments as they are, and the
  server as open as apt's binary today.
- **No image, the fallback:** where the pinned image isn't pulled (an install from before this,
  after `git pull` and before `bin/setup`; a user who said no to the pull; a bumped digest), Core
  runs a `llama-server` on `PATH`, (c)'s code anyway, and the doctor marks the image ✗ meanwhile.
  Without either, the model's error names `bin/setup`. Core decides at each start, so the rule is
  Core's, and the doctor asks it.

## Why whisper stays apt's

A container start costs 0.3 s (`R_podman_gpu`), against a clip's 0.63 s on the 890M
(`R_whisper_cli`): half again per clip, and dictation is per clip (`D_embedded`). whisper.cpp and
its models move slowly, and the host's Vulkan reaches NVIDIA's card too, with nothing to set up.

## What changes

- **`Packages::LIST`**, `bin/setup`'s first stage, runs before the config is read (no TOML before
  the bundle), so it can't know (a). `llama.cpp-tools`, `whisper.cpp` and
  `libggml0-backend-vulkan` leave it for `Doctor#models`, which checks what each embedded piece
  runs on. The install guide's apt line still carries what the default config needs, podman,
  `whisper.cpp` and the Vulkan backend, so only (c) meets a second `sudo`; `spec/site_spec.rb`'s
  "the guide's line is `LIST`" becomes `LIST` plus those.
- **`Doctor#models`:** before the model's download, the runtime: on (b) podman, then the image,
  pulled on a yes like a model; on (c) `llama-server` on `PATH`. Then `whisper-cli`.
- **`Hardware.probe`:** NVIDIA's driver from `/proc/driver/nvidia/version`, before anything runs;
  the devices from `--list-devices` through whichever runs the model, the container printing the
  same lines.
- **`Core::LlamaServer`:** `command:` is podman's on (b), and what follows the image is
  llama-server's own arguments, which the image takes as they are (`R_llama_cpp_image`):
  `podman run --rm --replace --name puri-llama-server --network host --device /dev/dri
  -e LLAMA_API_KEY -e HF_HOME=<hf home> -v <hf home>:<hf home>:ro,z <image>@sha256:… -hf …`.
  - `-e LLAMA_API_KEY` with no value keeps the key off both command lines.
  - `--replace --name`: a client killed outright leaves the container serving, and the next start
    stops it first. Puri's port is new each run, so the old server, which answers `/health` while
    it stops, can't pass for the new one; a restart within a run follows the child's own exit.
- **The image is pinned by digest** in Puri's code, so llama.cpp's version is a commit that
  `rake eval` has run.
- **Docs:** the guide's apt line, podman in and `llama.cpp-tools` out; `models.html#podman`
  becomes everyone's path, not Fedora's.

## Open questions

- `Q_no_way_out`: a model server with no way out at all, a stronger *private first* for the one
  process that reads every mail. `--network host` (below) is as open as apt's binary; does pasta,
  or an internal network, publish a port without an outbound route?
- `Q_floor`: on (c), apt's 8681 is the floor, so the default model must load there. Qwen 3.5 4B
  does; the Ornith tip on NVIDIA needs Ornith to load on 8681 too, or to say it doesn't.
- `Q_nvidia_detect`: NVIDIA's driver, not its PCI vendor: with nouveau, the image's own Mesa may
  reach the card through `/dev/dri`. On a laptop with Intel or AMD graphics and a GeForce, the
  driver loaded means (c), or the model lands on the slower built-in graphics. Either way two
  Vulkan devices remain, in (c) apt's llama.cpp seeing both, in (b) with nouveau the container
  getting both through `/dev/dri`: does llama.cpp take the GeForce, or split the model across the
  two? Untried; `GGML_VK_VISIBLE_DEVICES` would pin it.
- `Q_pull`: 924 MB (`R_llama_cpp_image`), for the question before the pull; podman's own
  progress, or the doctor's bar?
- `Q_probe_key`: the image's `/v1/models` wants the key, where 8681's doesn't. Does
  pikuri-conversations' boot probe, and anything else of Puri's that asks the embedded server,
  send it?
- `Q_gpu`: the image sees the 890M through `/dev/dri` (`R_llama_cpp_image`); does a turn run as
  fast as on 26.10's b10438 there?
- `Q_bump`: who bumps the digest, and how: a rake task that pulls the newest, runs the eval and
  writes the digest?
- `Q_end_to_end_test`: `rake end_to_end_test` runs `bin/setup` in a podman container, and Puri never
  starts there, but the doctor's `Hardware.probe` would now run the image. The default run already
  declines the models' download, so it declines the image's pull the same way, and with no image
  the doctor skips the probe: no podman inside podman. Only `MODELS=1` then needs one, to pull the
  image and probe through it. `spec/setup_spec.rb` needs a podman stand-in either way.
- `Q_fedora`: the first stage knows only dpkg. Fedora's llama.cpp runs on AMD alone, through
  ROCm, so (c) there means the processor.
- `Q_cdi_later`: once `nvidia-container-toolkit` reaches `resolute-updates`, (c) could become
  "install the toolkit" and drop apt's llama.cpp. First, on the RTX 4060: does
  `podman run --rm --device nvidia.com/gpu=all ghcr.io/ggml-org/llama.cpp:server-vulkan --list-devices`
  list `Vulkan0: NVIDIA GeForce RTX 4060`? And how does `server-cuda` compare
  (`measure-an-8gb-card.md`)?

## Graduates to

`D_embedded` rewritten (who runs the model, by graphics), `D_setup` (the first stage against the
doctor), `R_podman_gpu` as it stands; `install.html`, `models.html`; `LlamaServer`'s, `Hardware`'s
and `Packages`' doc comments.
