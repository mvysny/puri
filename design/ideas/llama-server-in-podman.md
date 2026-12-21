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

## Built: Core (2026-12-21)

`Core::LlamaServer::Runtime` picks what runs the child before each start, as decided; its doc
comment has the podman line. Beyond the plan:

- **The image is pinned by its manifest list's digest**, b13559, so every architecture matches.
- **`LLAMA_CACHE=<hub cache>`**, the same rule `HubCache` reads, and the cache mounted there.
- **`--pull never`**: a download is the setup's to ask about.
- **`--device /dev/dri` only where it exists**, or podman refuses to start on a box without it.
- **Puri Web's container is `puri-web-llama-server`**: Desktop and Web may share a box, and each
  start replaces the container of its own name.
- pikuri-conversations' probe sends the conversation's key to `/props` and `/v1/models`, which
  b13559 wants (`R_llama_cpp_image`).

## Built: the setup (2026-12-21)

As planned: `Packages::LIST` is Puri's own, `Packages::MODELS` what the guide's config runs its
models on, the guide's apt lines both; `Setup::ModelRuntime` checks the model's runtime and
dictation's `whisper-cli` once the config is read, asks before pulling the image, and prints the
apt line for anything missing; `Hardware.probe` runs `--list-devices` through
`Runtime#devices_command`, a container of no name, which can't replace a model being served.
Beyond the plan:

- **The question names the download's size, 322 MB on x86-64** (`Runtime::IMAGE_BYTES`, 924 MB
  unpacked), and its source, GitHub. podman prints its own progress.
- **The guide's step 3 pulls the image** by the same digest (`spec/site_spec.rb` holds it to
  `Runtime::IMAGE`), and says NVIDIA's graphics take apt's llama.cpp; the sources list names
  llama.cpp's image; uninstalling names `podman image prune --all`.
- **`spec/setup_spec.rb` skips its two model runs on NVIDIA's driver**, where the doctor takes the
  other path; `model_runtime_spec.rb` has that path.

## What changes still

- **Docs:** `models.html#podman` and the guide's Fedora notes still run the container by hand,
  behind a `url`; Puri now runs it itself where podman has the image, Fedora included.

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
- `Q_gpu`: the image sees the 890M through `/dev/dri` (`R_llama_cpp_image`); does a turn run as
  fast as on 26.10's b10438 there?
- `Q_bump`: who bumps the digest, and how: a rake task that pulls the newest, runs the eval and
  writes the digest? b13559 is pinned untried by `rake eval`; the owner's 890M has b13043.
- `Q_end_to_end_test`: the default run declines the image's pull as it declines the models', and
  with no image the doctor skips the probe. `MODELS=1` pulls it, which wants podman inside podman:
  untried. Not yet run since the setup changed.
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
