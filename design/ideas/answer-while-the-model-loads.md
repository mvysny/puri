# A question asked while the model loads

Puri used to run llama-server itself, and an agent on it waited for the load, its conversation
saying "Starting the model…". The server is the user's now (`D_model_server`), and both start at
login, so a question asked in its first seconds, or during its first download, meets a server that
refuses the connection or answers 503.

- **What the user sees today:** untried. The turn should fail with the server's error, and
  pikuri-conversations caches a failed probe for a minute, so the context readout may stay wrong
  that long.
- **Wait again, for any llama-server:** `/health` answers 503 while it loads and 200 once it has,
  without the key. An agent's boot could wait on a 503, showing "Starting the model…", and fail at
  once on a refused connection. pikuri-conversations' probe may be the better place for it.
