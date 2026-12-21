# Bumping the llama.cpp image

`LlamaServer::Runtime::IMAGE` pins b13559 by its digest (`D_llama_image`), with `IMAGE_BYTES`, the
x86-64 download, beside it, and `docs/install.html`'s step 3 pulls the same digest
(`spec/site_spec.rb`). A bump changes all three.

- **Before the first bump, measure b13559:** `rake eval` hasn't run on it; the owner's numbers are
  26.10's b10438 (`R_model_eval`). On the 890M, does a turn run as fast in the container as on
  b10438?
- **A rake task:** pull `server-vulkan`, read its manifest list's digest and the x86-64 layers'
  size, run the eval, write the three places.
- **`rake end_to_end_test MODELS=1`** pulls the image inside the test's own container, podman in
  podman: untried, so a bump's pull is checked by hand.
