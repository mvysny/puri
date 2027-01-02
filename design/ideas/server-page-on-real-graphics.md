# Try the server page on real graphics

`docs/server.html` was run as written in an Ubuntu 26.04 VM and as a like file on Fedora 45, with a
135M model and no GPU (`R_llama_quadlet`). The owner runs what's left. Whatever fails is a fix to the
page; once all three have run, their findings go into `R_llama_quadlet` and this file goes.

## The podman service, on the 890M

Follow the page top to bottom, `render` and the restart included. The owner's router has run
Qwen4's bigger `UD-Q4_K_XL`, tools and all; the guide's `UD-IQ4_XS` and its `Exec` line are untried
(`R_qwen4_memory`).

- Does `podman exec llama-server /app/llama-server --list-devices` name the Radeon?
- Does `UD-IQ4_XS` load at 64K, and Puri answer with a tool call? `journalctl --user -u llama-server | grep print_timing`
  has the tokens a second, to set against `R_model_eval`'s.
- Log out, or restart with `enable-linger` on and don't log in: over ssh, does `--list-devices`
  still name it?
- How much memory does it take, on the graphics and beside them (radeontop and htop, before and
  after the start)? The page says up to 26 GB lent and 25 to 27 GB in all.
- With `ttm.pages_limit=6815744`, as on a 32 GB computer: does `--list-devices` say 26000 MiB or more,
  and the whole model still fit the graphics?

## NVIDIA through the container toolkit, on the RTX 4060

Its 8 GB don't hold the guide's model, so try the toolkit with a small one.

The page says "Not tried yet" there. Install the toolkit from NVIDIA's repository, 1.20.3 or newer.

- After a restart, does `nvidia-ctk cdi list` list `nvidia.com/gpu=all`? If not, does
  `sudo systemctl enable --now nvidia-cdi-refresh.path nvidia-cdi-refresh.service` bring it?
- With the page's three lines in the file, does `--list-devices` name the card, and Puri answer?
- Does it still, after the next driver upgrade?
- Does `server-vulkan` with the same `AddDevice` name the card too? It's 322 MB to `server-cuda`'s
  2.7 GB; if it's as fast, the page should use it.
- On Fedora, if one is at hand: does it start without `SecurityLabelDisable=true`?

Then take "Not tried yet" off the page, or say what it takes.

## Dictation's page, on the 890M

`docs/dictation.html` ran on Fedora 45 with no GPU (`R_whisper_server`).

- Does `journalctl --user -u whisper-server` lack `no GPU found`, and how long does a short clip take?
- Its `main-cuda` lines are untried too: does a clip run on the RTX 4060 with them?

## A laptop with two GPUs, if one is at hand

Intel's or AMD's graphics and a GeForce leave llama.cpp two Vulkan devices, in the container on
nouveau, with apt's llama.cpp on NVIDIA's driver. Does it take the GeForce, or split the model
across both? `GGML_VK_VISIBLE_DEVICES` would pin it, a line for the page.
