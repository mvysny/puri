# The model server with no way out

llama-server is the one process that reads every mail Puri reads. Since `D_llama_image` it runs in
a container, which could have no network at all: a stronger *private first* than apt's binary can
give, since a compromised or careless build could then reach nobody. Today the container shares
the host's network (`--network host`), as open as apt's binary.

`--network none` closes the port Puri talks to as well, so it needs another way in:

- **pasta or an internal podman network:** does either publish a port on the host's loopback with
  no outbound route from the container? llama-server then listens on `0.0.0.0` inside, `-p
  127.0.0.1:<port>:<port>` outside.
- **A Unix socket in a mounted folder:** does llama-server listen on one? Puri's transport is
  pikuri's RubyLLM over HTTP, so this one also needs pikuri.

Check whichever works with a request from inside the container to the outside, which must fail,
and Puri's own turn, which must not.
