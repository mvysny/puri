# The model server with no way out

llama-server is the one process that reads every mail Puri reads. `docs/server.html` runs it in a
container, which could have no way out at all: a stronger *private first* than apt's binary can
give, since a compromised or careless build could then reach nobody. Today the container has
podman's default network, so it can reach the internet, which `-hf` needs for the download.

- **An internal podman network:** a `.network` file beside the service's, `Internal=true`. Does it
  still publish a port on the host's loopback, rootless?
- **The download** then needs a step of its own, before the service starts, and each new model the
  same: more for the user to do. Is it worth a second file, or an optional section?

Check whichever works with a request from inside the container to the outside, which must fail,
and Puri's own turn, which must not.
