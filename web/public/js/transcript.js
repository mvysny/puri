/**
 * The transcript: block elements by the server's block id, each frame's HTML placed as it came.
 *
 *     const transcript = initTranscript();
 *     transcript.upsert({ id, kind, html });   // a `block` frame: a new block appended, a known one refilled
 *     transcript.apply(snapshot.blocks);       // a `snapshot`: the server's order, anything else dropped
 *     transcript.remove(id);
 *     transcript.follow();                     // this tab just asked: show the bottom
 *
 * Markup contract: `#transcript` must exist, or the first call throws. A block is
 * `div.block.<kind>#block-<id>` with `data-id`, as Web::Blocks.div renders it into the page, so a
 * streamed block and a reloaded one are the same element; `style.css` draws each kind.
 *
 * Call once.
 *
 * @returns {{upsert: (block: {id: string, kind: string, html: string}) => void,
 *   apply: (blocks: {id: string, kind: string, html: string}[]) => void,
 *   remove: (id: string) => void, follow: () => void}}
 */
export const initTranscript = () => {
  const pane = document.getElementById('transcript');

  // The HTML each element was last filled with: a snapshot that agrees with the page then
  // touches nothing, and a selection survives it.
  const filled = new WeakMap();

  // Stays at the bottom only when the reader is there: scrolling up to re-read survives a stream.
  const nearBottom = () => pane.scrollHeight - pane.scrollTop - pane.clientHeight < 48;

  const place = ({ id, kind, html }) => {
    let el = document.getElementById(`block-${id}`);
    if (!el) {
      el = document.createElement('div');
      el.id = `block-${id}`;
      el.dataset.id = id;
    }
    el.className = `block ${kind}`;
    if (filled.get(el) !== html) {
      // A thought streams, refilled per delta: one the reader opened stays open.
      const open = el.querySelector('details')?.open;
      el.innerHTML = html;
      if (open) el.querySelector('details').open = true;
      filled.set(el, html);
    }
    return el;
  };

  return {
    upsert(block) {
      const stick = nearBottom();
      const el = place(block);
      if (!el.parentNode) pane.append(el);
      if (stick) pane.scrollTop = pane.scrollHeight;
    },

    // Walks the page and the snapshot together, never emptying the pane first: the browser
    // paints between frames, and a pane emptied and refilled blinks.
    apply(blocks) {
      const stick = nearBottom();
      let next = pane.firstElementChild;
      blocks.forEach((block) => {
        const el = place(block);
        if (el === next) next = next.nextElementSibling;
        else pane.insertBefore(el, next);
      });
      while (next) {
        const after = next.nextElementSibling;
        next.remove();
        next = after;
      }
      if (stick) pane.scrollTop = pane.scrollHeight;
    },

    remove(id) {
      document.getElementById(`block-${id}`)?.remove();
    },

    follow() {
      pane.scrollTop = pane.scrollHeight;
    },
  };
};
