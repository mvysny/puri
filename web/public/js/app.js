// The page's spine: one EventSource fanned out to the transcript, the turn's activity, the
// status line and the drawer's list, and the calls the page makes. Every frame's markup was
// rendered on the server; this places it, or sets text, and builds none.
//
// Markup contract: every id below is index.erb's (spec/puri/web/client_contract_spec.rb); a
// missing one is null, and its first use throws. `body.drawer-open` and a row's `.current` are
// style.css's.
import { initTranscript } from './transcript.js';

const root = document.documentElement;
// Web::Mount's path, "/puri", which every URL starts with: a proxy in front sends it on.
const base = root.dataset.base;
// The conversation shown, empty until the first question names one.
let viewing = root.dataset.conversation;

const transcript = initTranscript();
const composer = document.getElementById('composer');
const prompt = document.getElementById('prompt');
const stop = document.getElementById('stop');
const activity = document.getElementById('activity');
const activityStatus = document.getElementById('activity-status');
const pending = document.getElementById('pending');
const title = document.getElementById('title');
const statusModel = document.getElementById('status-model');
const statusContext = document.getElementById('status-context');
const conversations = document.getElementById('conversations');

const post = (path, fields) => fetch(`${base}${path}`, { method: 'POST', body: new URLSearchParams(fields) });

const showActivity = ({ state, status }) => {
  activity.dataset.state = state;
  activityStatus.textContent = status;
  stop.hidden = state === 'idle';
};

const showStatus = ({ model, context }) => {
  statusModel.textContent = model;
  statusContext.textContent = context;
};

const showPending = (texts) => {
  pending.replaceChildren(...texts.map((text) => {
    const item = document.createElement('li');
    item.textContent = text;
    return item;
  }));
};

// The list is the same for every tab; this one marks its own row, and takes its title from it.
const markCurrent = () => {
  conversations.querySelectorAll('.conversation').forEach((row) => {
    const current = row.dataset.id === viewing;
    row.classList.toggle('current', current);
    if (current) title.textContent = document.title = row.dataset.title;
  });
};

let source = null;

// Every connection starts from the whole conversation, so a reconnect catches up on what it
// missed, a phone's sleep included.
const connect = () => {
  source?.close();
  const query = viewing ? `?conversation=${encodeURIComponent(viewing)}` : '';
  source = new EventSource(`${base}/events${query}`);
  source.addEventListener('snapshot', (e) => {
    const snapshot = JSON.parse(e.data);
    transcript.apply(snapshot.blocks);
    showActivity(snapshot.activity);
    showStatus(snapshot.status);
    showPending(snapshot.pending);
  });
  source.addEventListener('block', (e) => transcript.upsert(JSON.parse(e.data)));
  source.addEventListener('remove', (e) => transcript.remove(JSON.parse(e.data).id));
  source.addEventListener('activity', (e) => showActivity(JSON.parse(e.data)));
  source.addEventListener('status', (e) => showStatus(JSON.parse(e.data)));
  source.addEventListener('pending', (e) => showPending(JSON.parse(e.data).texts));
  source.addEventListener('conversations', (e) => {
    conversations.innerHTML = JSON.parse(e.data).html;
    markCurrent();
  });
};

connect();
markCurrent();

// Safari may close a sleeping page's stream for good rather than retry it.
document.addEventListener('visibilitychange', () => {
  if (document.visibilityState === 'visible' && source.readyState === EventSource.CLOSED) connect();
});

const grow = () => {
  prompt.style.height = 'auto';
  prompt.style.height = `${prompt.scrollHeight}px`;
};
prompt.addEventListener('input', grow);

prompt.addEventListener('keydown', (e) => {
  if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) {
    e.preventDefault();
    composer.requestSubmit();
  }
});

composer.addEventListener('submit', async (e) => {
  e.preventDefault();
  const text = prompt.value;
  if (!text.trim()) return;
  prompt.value = '';
  grow();
  const response = await post('/ask', { conversation: viewing, prompt: text }).catch(() => null);
  if (!response?.ok) {
    prompt.value = text;
    grow();
    // Not a turn's state: the next activity frame replaces it.
    activity.dataset.state = 'failed';
    activityStatus.textContent = 'Not sent';
    return;
  }
  const id = await response.text();
  if (id !== viewing) {
    viewing = id;
    root.dataset.conversation = id;
    history.replaceState(null, '', `${base}/c/${encodeURIComponent(id)}`);
    connect();
    markCurrent();
  }
  transcript.follow();
});

stop.addEventListener('click', () => post('/cancel', { conversation: viewing }));

document.getElementById('transcript').addEventListener('click', (e) => {
  const button = e.target.closest('button[data-answer]');
  if (!button) return;
  const block = button.closest('.block');
  block.querySelectorAll('button[data-answer]').forEach((each) => { each.disabled = true; });
  post('/answer', { conversation: viewing, confirmation: block.dataset.id, approved: button.dataset.answer });
});

document.getElementById('drawer-open').addEventListener('click', () => document.body.classList.add('drawer-open'));
document.getElementById('drawer-close').addEventListener('click', () => document.body.classList.remove('drawer-open'));

conversations.addEventListener('click', async (e) => {
  const button = e.target.closest('button.delete');
  if (!button) return;
  const row = button.closest('.conversation');
  if (!confirm(`Delete “${row.dataset.title}”? This can't be undone.`)) return;
  const response = await post('/delete', { conversation: row.dataset.id });
  if (response.ok && row.dataset.id === viewing) location.href = `${base}/`;
});
