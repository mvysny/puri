# Try the server page on real graphics

`docs/server.html` was run as written in an Ubuntu 26.04 VM and as a like file on Fedora 45, with a
135M model and no GPU (`R_llama_quadlet`). The owner runs what's left. Whatever fails is a fix to the
page; once all three have run, their findings go into `R_llama_quadlet` and this file goes.

## The podman service, on the 890M

Follow the page top to bottom, `render` and the restart included.

- Does `podman exec llama-server /app/llama-server --list-devices` name the Radeon?
- Does Qwen load at 64K, and Puri answer? `journalctl --user -u llama-server | grep print_timing`
  has the tokens a second, to set against `R_model_eval`'s.
- Log out, or restart with `enable-linger` on and don't log in: over ssh, does `--list-devices`
  still name it?
- Ornith, by "Another model": does it load, and answer?

## NVIDIA through the container toolkit, on the RTX 4060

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
- Does the server fit beside Qwen at 64K on an 8 GB card?
- Its `main-cuda` lines are untried too: does a clip run on the RTX 4060 with them?

## NVIDIA through Ubuntu's own llama.cpp, on the RTX 4060

- Does the log name the card, and Qwen load on 8681?
- Does Ornith load on 8681 at all? It needn't fit the card.

## A laptop with two GPUs, if one is at hand

Intel's or AMD's graphics and a GeForce leave llama.cpp two Vulkan devices, in the container on
nouveau, with apt's llama.cpp on NVIDIA's driver. Does it take the GeForce, or split the model
across both? `GGML_VK_VISIBLE_DEVICES` would pin it, a line for the page.
