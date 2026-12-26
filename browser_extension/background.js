// Nexus's browser extension: lets Nexus's agents use the tabs shared
// with them, those of the yellow "Nexus" tab group (theirs, and any the user
// puts there or shares with the toolbar button). Nexus is reached through
// its native messaging host (macos/BrowserBridge/host.c), which passes
// messages to Nexus (lib/browser/browser_bridge.dart) and back.
//
// Nexus asks {id, method, params} and is answered {id, result} or
// {id, error}; what happens is told as {type: "event", event, ...}.
//
// Kept thin, so that Nexus grows without it: what an agent does in a page
// is Nexus's, through the DevTools protocol passed on as it is (cdp, with
// the sessions of a page's frames and workers, and their events); the
// browser's tabs and windows through their APIs passed on too (call,
// subscribe). This keeps alone what only it can: the line round the tabs
// shared, which nothing Nexus asks crosses, and the toolbar button. A
// new method here is said in CAPABILITIES; BRIDGE goes up only for a change
// an older Nexus would get wrong.

const HOST = 'dev.nexus.browser';
const GROUP = 'Nexus';
const GROUP_COLOR = 'yellow';
const PROTOCOL = '1.3';
// What Nexus and this extension say to each other: one more with each
// change the other has to know of (lib/browser/browser_bridge.dart).
const BRIDGE = 1;
// What Nexus may ask of this version, beyond BRIDGE 1's first methods
// (tabs.*, cdp, detach, watch): told in the hello.
const CAPABILITIES = ['cdp.session', 'call', 'subscribe', 'configure'];
let port = null;
let connected = false; // To Nexus, not just its host.
const attached = new Set(); // Tabs the debugger is attached to.
let watching = null; // The tab Nexus watches the user in, recording.
// How Nexus wants it (configure), as long as it is connected.
const DEFAULTS = { followOpeners: true };
let config = { ...DEFAULTS };
const subscribed = new Set(); // The browser's events Nexus is told of.

// --- The connection.

function connect() {
  if (port) return;
  try {
    port = chrome.runtime.connectNative(HOST);
  } catch (error) {
    port = null;
    return;
  }
  port.onMessage.addListener(received);
  port.onDisconnect.addListener(() => {
    // The host is not installed, or the browser let it go.
    port = null;
    setConnected(false);
  });
}

function setConnected(value) {
  if (connected === value) return;
  connected = value;
  // Nexus gone: nothing watches any more, and the next one says again
  // what it wants.
  if (!value) {
    watching = null;
    config = { ...DEFAULTS };
    subscribed.clear();
  }
  showState();
  if (value) hello();
}

async function hello() {
  // Whether the user let it reach file:// pages and local files (to open an
  // HTML file, to choose files for a page's input): "Allow access to file
  // URLs", off till they turn it on, the extension reloaded when they do.
  // The browser shows that switch only to an extension that could want it:
  // activeTab, in the manifest for that alone, makes this one such.
  const [fileAccess, version, identity] = await Promise.all([
    chrome.extension.isAllowedFileSchemeAccess().catch(() => null),
    // The engine, which tells a browser that borrows another's name (Cent
    // Browser says Google Chrome): its version is what differs.
    chromiumVersion(),
    profileIdentity().catch(() => null),
    withGroupLock(consolidatedGroups).catch(() => null),
  ]);
  if (!connected) return;
  send({
    type: 'hello',
    protocol: BRIDGE,
    capabilities: CAPABILITIES,
    browser: browserName(),
    engine: version ? `Chromium ${version}` : 'Chromium',
    version: chrome.runtime.getManifest().version,
    fileAccess,
    profileToken: identity?.token ?? null,
    profileProbe: identity?.probe ?? null,
  });
}

function randomHex(length = 16) {
  const bytes = new Uint8Array(length);
  crypto.getRandomValues(bytes);
  return Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
}

// A persistent mark plus a fresh per-connect probe kept in this profile's own
// IndexedDB (which needs no manifest permission), flushed to disk before
// hello: writing a fresh probe each time keeps it in the active uncompressed
// WAL log after LevelDB compaction and prevents cloned profile folders from
// colliding when Nexus matches the folder to Local State.
function profileIdentity() {
  const empty = { token: null, probe: null };
  let timer;
  return Promise.race([
    writeProfileIdentity(empty),
    new Promise((resolve) => {
      timer = setTimeout(() => resolve(empty), 1500);
    }),
  ]).finally(() => clearTimeout(timer));
}

function writeProfileIdentity(empty) {
  return new Promise((resolve) => {
    if (typeof indexedDB === 'undefined') {
      resolve(empty);
      return;
    }
    let open;
    try {
      open = indexedDB.open('nexus-profile', 1);
    } catch (error) {
      resolve(empty);
      return;
    }
    open.onupgradeneeded = () => {
      const db = open.result;
      if (!db.objectStoreNames.contains('meta')) {
        db.createObjectStore('meta');
      }
    };
    open.onerror = () => resolve(empty);
    open.onblocked = () => resolve(empty);
    open.onsuccess = () => {
      const db = open.result;
      let done = false;
      const finish = (value) => {
        if (done) return;
        done = true;
        try {
          db.close();
        } catch (error) {
          // Closed already.
        }
        resolve(value);
      };
      try {
        let tx;
        try {
          tx = db.transaction('meta', 'readwrite', { durability: 'strict' });
        } catch (error) {
          tx = db.transaction('meta', 'readwrite');
        }
        const store = tx.objectStore('meta');
        const get = store.get('token');
        let token = null;
        let probe = null;
        get.onsuccess = () => {
          if (typeof get.result === 'string' && get.result.length >= 16) {
            token = get.result;
          } else {
            token = randomHex(16);
            store.put(token, 'token');
          }
          probe = randomHex(16);
          store.put(probe, 'probe');
        };
        get.onerror = () => finish(empty);
        tx.oncomplete = () => finish({ token, probe });
        tx.onerror = () => finish(empty);
        tx.onabort = () => finish(empty);
      } catch (error) {
        finish(empty);
      }
    };
  });
}

// The Chromium under the browser: the one in its user agent's full list,
// where it says, else its user agent's Chrome/…
async function chromiumVersion() {
  try {
    const { fullVersionList } = await navigator.userAgentData.getHighEntropyValues(['fullVersionList']);
    const chromium = fullVersionList?.find((b) => b.brand === 'Chromium');
    if (chromium?.version) return chromium.version;
  } catch (error) {
    // Not there, or not let: the user agent says.
  }
  return /(?:Chrome|Chromium)\/([\d.]+)/.exec(navigator.userAgent)?.[1] ?? null;
}

// The toolbar button's badge and title: recording, connected, or not.
function showState() {
  chrome.action.setBadgeBackgroundColor({ color: '#c0392b' });
  chrome.action.setBadgeText({ text: watching !== null ? 'REC' : connected ? '' : '!' });
  chrome.action.setTitle({
    title:
      watching !== null
        ? 'Nexus is watching: click when you are done'
        : connected
          ? 'Nexus: connected'
          : 'Nexus: not running',
  });
}

// Whether Nexus is connected, given a moment to: a worker just woken has
// its host to start, which then finds Nexus.
async function connection() {
  for (let waited = 0; !connected && port && waited < 1500; waited += 100) {
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
  return connected;
}

function browserName() {
  const brands = navigator.userAgentData?.brands ?? [];
  const named = brands.find((b) => !/Not.A.Brand|Chromium/i.test(b.brand));
  return named?.brand ?? brands.find((b) => /Chromium/i.test(b.brand))?.brand ?? 'Chromium';
}

function send(message) {
  if (!port) return;
  try {
    port.postMessage(message);
  } catch (error) {
    // Gone: onDisconnect says so.
  }
}

function event(name, fields) {
  if (connected) send({ type: 'event', event: name, ...fields });
}

async function received(message) {
  if (message.type === 'bridge') {
    setConnected(message.connected === true);
    return;
  }
  if (message.id === undefined) return;
  try {
    const result = await handle(message.method, message.params ?? {});
    send({ id: message.id, result: result ?? null });
  } catch (error) {
    send({ id: message.id, error: String(error?.message ?? error) });
  }
}

// --- What Nexus asks.

async function handle(method, params) {
  switch (method) {
    case 'tabs.list':
      // The shared ones alone: the others are the user's own.
      return (await sharedTabs()).map(describe);
    case 'tabs.create':
      return describe(await createTab(params.url, params.active !== false));
    case 'tabs.close':
      await sharedTab(params.tabId);
      await closeTabs(params.tabId);
      return null;
    case 'tabs.activate': {
      const tab = await sharedTab(params.tabId);
      await chrome.tabs.update(tab.id, { active: true });
      await chrome.windows.update(tab.windowId, { focused: true });
      return null;
    }
    case 'cdp': {
      const { tabId, sessionId, method } = params;
      await sharedTab(tabId);
      const membership = shared.get(tabId);
      await attach(tabId, membership);
      await checkMembership(tabId, membership);
      // A frame's or worker's session is scoped to the same root tab.
      const target = sessionId ? { tabId, sessionId } : { tabId };
      const result = await chrome.debugger.sendCommand(target, method, params.params ?? {});
      await checkMembership(tabId, membership);
      return result;
    }
    case 'call':
      return await call(params.api, params.args ?? []);
    case 'subscribe':
      // Those not passed on are left out: said back.
      subscribed.clear();
      for (const name of params.events ?? []) {
        if (EVENTS.includes(name)) subscribed.add(name);
      }
      return [...subscribed];
    case 'configure':
      config = { ...DEFAULTS, ...(params ?? {}) };
      return config;
    case 'detach':
      await detach(params.tabId);
      return null;
    case 'watch':
      // Recording what the user does in a tab: the button finishes it.
      if (params.tabId != null) await sharedTab(params.tabId);
      watching = params.tabId ?? null;
      showState();
      return null;
    default:
      throw new Error(`Unknown method ${method}`);
  }
}

function describe(tab) {
  return {
    tabId: tab.id,
    windowId: tab.windowId,
    title: tab.title ?? '',
    url: tab.url ?? tab.pendingUrl ?? '',
    active: tab.active,
    loading: tab.status === 'loading',
  };
}

// --- The browser's APIs, passed on: tabs, windows and tab groups, within
// the line round the tabs shared.

const APIS = ['tabs', 'windows', 'tabGroups'];

// Calls chrome.<api> (`tabs.update`, `windows.get`…) with [args]: a tab it
// names (a number first, or tabIds) has to be shared, a window one with a
// shared tab, a group Nexus's. What it answers keeps to the same: the
// shared tabs alone, Nexus's groups alone. A tab it makes is shared.
async function call(api, args) {
  const [space, name, ...rest] = String(api).split('.');
  const fn = chrome[space]?.[name];
  if (!APIS.includes(space) || rest.length || typeof fn !== 'function' || name.startsWith('on')) {
    throw new Error(`Not a method Nexus may call: ${api}`);
  }
  if (!Array.isArray(args)) throw new Error('args is a list');
  await guard(space, name, args);
  if (space === 'tabs' && name === 'remove') {
    await closeTabs(args[0]);
    return undefined;
  }
  if (space === 'windows' && name === 'remove') {
    const tabs = await chrome.tabs.query({ windowId: args[0] });
    const ids = tabs.map((t) => t.id).filter((id) => id !== undefined);
    for (const id of ids) {
      closing.add(id);
      await detach(id);
    }
    try {
      if (ids.length) await chrome.tabs.ungroup(ids).catch(() => {});
      await chrome.windows.remove(args[0]);
    } finally {
      setTimeout(() => {
        for (const id of ids) closing.delete(id);
      }, 0);
    }
    return undefined;
  }
  const result = await fn.apply(chrome[space], args);
  if (space === 'tabs' && name === 'create' && result?.id !== undefined) {
    await share(result);
    return describe(await sharedTab(result.id));
  }
  if (space === 'windows' && name === 'create') {
    for (const tab of result?.tabs ?? []) await share(tab);
    return await within(await chrome.windows.get(result.id, { populate: true }));
  }
  return await within(result);
}

async function guard(space, name, args) {
  const [first, second] = args;
  if (space === 'tabs') {
    const ids =
      typeof first === 'number'
        ? [first]
        : Array.isArray(first)
          ? first
          : typeof first?.tabIds === 'number'
            ? [first.tabIds]
            : (first?.tabIds ?? []);
    for (const tabId of ids) await sharedTab(tabId);
    if (name === 'create' && first?.openerTabId !== undefined) await sharedTab(first.openerTabId);
    // A tab put in a group: Nexus's.
    if (first?.groupId !== undefined) await ourGroup(first.groupId);
    if (name === 'move' && second?.windowId !== undefined) await sharedWindow(second.windowId);
    if (['query', 'create', 'getCurrent'].includes(name)) return;
    if (!ids.length && name !== 'create') throw new Error(`tabs.${name} needs a shared tab`);
  } else if (space === 'windows') {
    if (name === 'create' && first?.tabId !== undefined) await sharedTab(first.tabId);
    if (typeof first === 'number') await sharedWindow(first);
    // Closing a window closes the user's tabs in it too: one of Nexus's
    // alone.
    if (name === 'remove') {
      for (const tab of await chrome.tabs.query({ windowId: first })) await sharedTab(tab.id);
    }
  } else if (space === 'tabGroups') {
    if (typeof first === 'number') await ourGroup(first);
  }
}

// [value] with what is not Nexus's left out: tabs not shared, groups not
// its own, a window's tabs.
async function within(value) {
  if (Array.isArray(value)) {
    const kept = [];
    for (const item of value) {
      const inside = await within(item);
      if (inside !== undefined) kept.push(inside);
    }
    return kept;
  }
  if (value === null || typeof value !== 'object') return value;
  if (typeof value.index === 'number' && typeof value.windowId === 'number' && 'pinned' in value) {
    if (await sharedTabIs(value.id) && shared.get(value.id)?.groupId === value.groupId) return value;
    return undefined;
  }
  if ('collapsed' in value && 'color' in value) {
    const group = await chrome.tabGroups.get(value.id).catch(() => null);
    return isSharedGroup(value) && isSharedGroup(group) ? value : undefined;
  }
  if (Array.isArray(value.tabs)) return { ...value, tabs: await within(value.tabs) }; // A window.
  return value;
}

async function sharedWindow(windowId) {
  const tabs = await sharedTabs();
  if (!tabs.some((tab) => tab.windowId === windowId)) {
    throw new Error(`Window ${windowId} has no tab shared with Nexus.`);
  }
}

async function ourGroup(groupId) {
  const group = await chrome.tabGroups.get(groupId);
  if (!isSharedGroup(group)) throw new Error(`Group ${groupId} is not Nexus's.`);
}

// The browser's events Nexus may be told of (subscribe), as
// {event: "chrome", name, args}: of the shared tabs alone.
const EVENTS = [
  'tabs.onCreated',
  'tabs.onUpdated',
  'tabs.onActivated',
  'tabs.onMoved',
  'tabs.onRemoved',
  'tabs.onReplaced',
  'tabs.onAttached',
  'tabs.onDetached',
  'tabs.onZoomChange',
  'windows.onCreated',
  'windows.onRemoved',
  'windows.onFocusChanged',
  'windows.onBoundsChanged',
  'tabGroups.onUpdated',
];

// Known memberships identify transitions and let onRemoved report a tab
// that no longer exists. Current access always checks the browser.
const shared = new Map();

for (const name of EVENTS) {
  if (name === 'tabs.onRemoved') continue; // Handled with the close cleanup.
  const [space, on] = name.split('.');
  chrome[space][on].addListener(async (...args) => {
    if (!connected || !subscribed.has(name)) return;
    if (space === 'windows') {
      event('chrome', { name, args: await within(args) });
      return;
    }
    if (space === 'tabGroups') {
      const [group] = await within(args);
      if (group) event('chrome', { name, args: [group] });
      return;
    }
    const [first, second] = args;
    const tabId = typeof first === 'number' ? first : first?.tabId ?? first?.id;
    if (on === 'onReplaced' && !shared.has(second)) return;
    if (typeof tabId !== 'number' || !(await sharedTabIs(tabId))) return;
    const membership = shared.get(tabId);
    const kept = await within(args);
    if (kept.length === args.length && shared.get(tabId) === membership) {
      event('chrome', { name, args: kept });
    }
  });
}

async function sharedTabIs(tabId) {
  try {
    return await isShared(await chrome.tabs.get(tabId));
  } catch (error) {
    return false;
  }
}

// A tab a shared one opened (a link to a new tab, a popup) is shared too:
// what the agent clicked opened it.
chrome.tabs.onCreated.addListener(async (tab) => {
  if (!config.followOpeners || tab.openerTabId === undefined) return;
  if (!(await sharedTabIs(tab.openerTabId))) return;
  try {
    await share(tab);
    event('tab', { tab: describe(await sharedTab(tab.id)) });
  } catch (error) {
    // Closed already, or in a window of its own (a popup) with no group.
  }
});

// --- The tabs shared: the yellow "Nexus" group's, in any window.

// Serializes tab-group creation and deduplication so concurrent tabs.create or
// popup onCreated calls never race to create multiple "Nexus" groups.
let sharing = Promise.resolve();

function withGroupLock(work) {
  const next = sharing.then(work, work);
  sharing = next.catch(() => {});
  return next;
}

// Tabs being closed by Nexus right now: ungrouped before tabs.remove so
// Chrome 125+ Saved Tab Groups deletes an emptied "Nexus" group rather than
// archiving a duplicate closed "Nexus" chip on the tab-groups bar.
const closing = new Set();

async function closeTabs(tabIds) {
  const ids = (Array.isArray(tabIds) ? tabIds : [tabIds]).filter((id) => typeof id === 'number');
  if (!ids.length) return;
  for (const id of ids) {
    closing.add(id);
    await detach(id);
  }
  try {
    await chrome.tabs.ungroup(ids).catch(() => {});
    await chrome.tabs.remove(ids);
  } finally {
    setTimeout(() => {
      for (const id of ids) closing.delete(id);
    }, 0);
  }
}

function isSharedGroup(group) {
  return group?.title === GROUP && group.color === GROUP_COLOR;
}

async function groups() {
  try {
    return (await chrome.tabGroups.query({ title: GROUP, color: GROUP_COLOR })).filter(isSharedGroup);
  } catch (error) {
    // No window open: a browser left running in the background. It has no
    // group, and a window is made with the first tab asked for (createTab).
    if (/No current window/i.test(String(error?.message))) return [];
    throw error;
  }
}

// Merges duplicate open yellow "Nexus" tab groups within the same window into
// one primary group (emptying a duplicate group via tabs.group also causes
// Chrome to delete its duplicate Saved Tab Group entry).
async function consolidatedGroups() {
  const all = await groups();
  if (all.length <= 1) return all;
  const byWindow = new Map();
  const kept = [];
  for (const group of all) {
    const primary = byWindow.get(group.windowId);
    if (!primary) {
      byWindow.set(group.windowId, group);
      kept.push(group);
      continue;
    }
    try {
      const tabs = await chrome.tabs.query({ groupId: group.id });
      const ids = tabs.map((t) => t.id).filter((id) => id !== undefined);
      if (ids.length) {
        await chrome.tabs.group({ tabIds: ids, groupId: primary.id });
        for (const id of ids) {
          if (shared.has(id)) shared.set(id, { groupId: primary.id });
        }
      }
    } catch (error) {
      // Closed meanwhile.
    }
  }
  return kept;
}

async function sharedTabs() {
  const tabs = [];
  for (const group of await groups()) {
    for (const tab of await chrome.tabs.query({ groupId: group.id })) {
      const current = await chrome.tabs.get(tab.id).catch(() => null);
      if (current?.groupId === group.id && await isShared(current)) tabs.push(current);
    }
  }
  return tabs;
}

async function isShared(tab) {
  if (tab.groupId === undefined || tab.groupId < 0) return false;
  const group = await chrome.tabGroups.get(tab.groupId).catch(() => null);
  if (!isSharedGroup(group)) return false;
  if (shared.get(tab.id)?.groupId !== group.id) shared.set(tab.id, { groupId: group.id });
  return true;
}

function notShared(tabId) {
  return new Error(`Tab ${tabId} is not shared with Nexus.`);
}

async function sharedTab(tabId) {
  const tab = await chrome.tabs.get(tabId);
  if (!(await isShared(tab))) throw notShared(tabId);
  return tab;
}

async function checkMembership(tabId, membership) {
  if (!membership || shared.get(tabId) !== membership ||
      !(await sharedTabIs(tabId)) || shared.get(tabId) !== membership) {
    throw notShared(tabId);
  }
}

// A tab of the group's: in the window the group is in, else in the last
// focused one, else in a new window.
async function createTab(url, active) {
  const [group] = await withGroupLock(consolidatedGroups);
  let windowId = group?.windowId;
  if (windowId === undefined) {
    try {
      windowId = (await chrome.windows.getLastFocused({ windowTypes: ['normal'] })).id;
    } catch (error) {
      windowId = undefined;
    }
  }
  let tab;
  if (windowId === undefined) {
    const window = await chrome.windows.create({ url: url || 'about:blank', focused: active });
    tab = window.tabs[0];
  } else {
    tab = await chrome.tabs.create({ url: url || 'about:blank', windowId, active });
  }
  await share(tab);
  return sharedTab(tab.id);
}

function share(tab) {
  return withGroupLock(async () => {
    const fresh = await chrome.tabs.get(tab.id);
    const openGroups = await consolidatedGroups();
    const group = openGroups.find((g) => g.windowId === fresh.windowId);
    if (group && isSharedGroup(await chrome.tabGroups.get(group.id).catch(() => null))) {
      if (fresh.groupId !== group.id) {
        await chrome.tabs.group({ tabIds: fresh.id, groupId: group.id });
      }
      await sharedTab(fresh.id);
      return;
    }
    const groupId = await chrome.tabs.group({
      tabIds: fresh.id,
      createProperties: { windowId: fresh.windowId },
    });
    await chrome.tabGroups.update(groupId, { title: GROUP, color: GROUP_COLOR });
    await sharedTab(fresh.id);
  });
}

// The toolbar button: shares the tab in front with Nexus, or stops; while
// Nexus watches the user, says they are done. When disconnected,
// opens local help.
chrome.action.onClicked.addListener(async (tab) => {
  connect();
  if (!(await connection())) {
    await chrome.tabs.create({
      url: chrome.runtime.getURL('help.html'),
      index: tab.index + 1,
    });
    return;
  }
  if (watching !== null) {
    const tabId = watching;
    if (await sharedTabIs(tabId)) {
      if (watching === tabId) event('watchDone', { tabId });
      return;
    }
    await revoke(tabId);
  }
  if (await sharedTabIs(tab.id)) {
    await chrome.tabs.ungroup(tab.id);
    await revoke(tab.id);
  } else {
    await share(tab);
  }
});

// --- The debugger, attached to a shared tab the first time Nexus asks
// it something; what it tells goes to Nexus.

// Serialize changes to each tab's debugger attachment, including a revoke
// that arrives while Chrome is still attaching.
const debuggerChanges = new Map();

async function changeDebugger(tabId, change) {
  const pending = (debuggerChanges.get(tabId) ?? Promise.resolve()).then(change, change);
  debuggerChanges.set(tabId, pending);
  try {
    return await pending;
  } finally {
    if (debuggerChanges.get(tabId) === pending) debuggerChanges.delete(tabId);
  }
}

function attach(tabId, membership) {
  return changeDebugger(tabId, async () => {
    await checkMembership(tabId, membership);
    if (attached.has(tabId)) return;
    try {
      await chrome.debugger.attach({ tabId }, PROTOCOL);
    } catch (error) {
      // Attached already (by this extension, before the worker restarted).
      if (!/already attached/i.test(String(error?.message))) throw error;
    }
    attached.add(tabId);
  });
}

function detach(tabId) {
  return changeDebugger(tabId, async () => {
    if (!attached.delete(tabId)) return;
    try {
      await chrome.debugger.detach({ tabId });
    } catch (error) {
      // Gone already.
    }
  });
}

let debuggerEvents = Promise.resolve();
chrome.debugger.onEvent.addListener((source, method, params) => {
  const { tabId, sessionId } = source;
  const membership = shared.get(tabId);
  if (!connected || !membership) return;
  // Keep the protocol events in order while checking their root tabs.
  debuggerEvents = debuggerEvents.then(async () => {
    try {
      await checkMembership(tabId, membership);
    } catch {
      return;
    }
    event('cdp', { tabId, ...(sessionId ? { sessionId } : {}), method, params: params ?? {} });
  });
  return debuggerEvents;
});

chrome.debugger.onDetach.addListener(async ({ tabId }, reason) => {
  if (tabId === undefined) return;
  attached.delete(tabId);
  const membership = shared.get(tabId);
  if (membership && await sharedTabIs(tabId) && shared.get(tabId) === membership) {
    event('detached', { tabId, reason });
  }
});

// --- Shared tabs' changes.

function stopWatching(tabId) {
  if (watching !== tabId) return;
  watching = null;
  showState();
}

async function revoke(tabId) {
  const wasShared = shared.delete(tabId);
  stopWatching(tabId);
  if (wasShared) event('unshared', { tabId });
  await detach(tabId);
}

chrome.tabGroups.onUpdated.addListener(async (group) => {
  if (!isSharedGroup(group)) {
    const revoked = [];
    for (const [tabId, membership] of shared) {
      if (membership.groupId === group.id) revoked.push(revoke(tabId));
    }
    await Promise.all(revoked);
    return;
  }
  const tabs = await chrome.tabs.query({ groupId: group.id }).catch(() => []);
  for (const tab of tabs) {
    if (!shared.has(tab.id) && (await sharedTabIs(tab.id))) event('tab', { tab: describe(tab) });
  }
});

chrome.tabs.onUpdated.addListener(async (tabId, change, tab) => {
  if (closing.has(tabId)) return;
  if (!('url' in change || 'title' in change || 'status' in change || 'groupId' in change)) return;
  if (await sharedTabIs(tabId)) event('tab', { tab: describe(tab) });
  else if ('groupId' in change) await revoke(tabId);
});

chrome.tabs.onRemoved.addListener((tabId, info) => {
  closing.delete(tabId);
  attached.delete(tabId);
  stopWatching(tabId);
  if (!shared.delete(tabId)) return;
  if (subscribed.has('tabs.onRemoved')) {
    event('chrome', { name: 'tabs.onRemoved', args: [tabId, info] });
  }
  event('closed', { tabId });
});

// --- Kept connected: at start, and now and then while Nexus is away
// (the host waits for it, which keeps this worker running).

chrome.action.setBadgeText({ text: '!' });
chrome.action.setBadgeBackgroundColor({ color: '#c0392b' });
chrome.runtime.onStartup.addListener(connect);
chrome.runtime.onInstalled.addListener(connect);
chrome.alarms.create('connect', { periodInMinutes: 1 });
chrome.alarms.onAlarm.addListener(connect);
connect();
