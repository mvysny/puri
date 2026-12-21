# NVIDIA's graphics in the container too

On NVIDIA's driver Puri runs the computer's llama-server, apt's 8681 by default, since the driver
reaches a container only through CDI (`D_llama_image`, `R_podman_gpu`). That leaves NVIDIA's users
on an old llama.cpp, and the default model has to load on it.

- **CDI once Ubuntu ships it:** `nvidia-container-toolkit` 1.19.0 sits in `resolute-proposed`
  since 2026-11-13. In `resolute-updates`, the doctor could ask for it on NVIDIA's driver, its
  `nvidia-cdi-refresh` rewriting the spec at each driver upgrade, and drop apt's llama.cpp. First,
  on the RTX 4060: does `podman run --rm --device nvidia.com/gpu=all <image> --list-devices` list
  `Vulkan0: NVIDIA GeForce RTX 4060`, and how does `server-cuda` compare
  (`measure-an-8gb-card.md`)? Fedora's toolkit package is in no better state.
- **Until then, 8681 is the floor:** Qwen 3.5 4B loads there. The doctor's Ornith tip on NVIDIA
  needs Ornith to load on 8681 too, or to say it doesn't.
- **Two GPUs:** a laptop with Intel or AMD graphics and a GeForce leaves llama.cpp two Vulkan
  devices, on NVIDIA's driver apt's llama.cpp, on nouveau the container through `/dev/dri`. Does it
  take the GeForce, or split the model across both? `GGML_VK_VISIBLE_DEVICES` would pin it.
