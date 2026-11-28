const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { resolve } = require('node:path');
const { test } = require('node:test');
const { runInNewContext } = require('node:vm');

const source = readFileSync(resolve(__dirname, '../../browser_extension/background.js'), 'utf8');

function browser() {
  const groups = new Map([
    [1, { id: 1, title: 'Nexus', color: 'yellow', windowId: 1, collapsed: false }],
    [2, { id: 2, title: 'Nexus', color: 'blue', windowId: 1, collapsed: false }],
    [3, { id: 3, title: 'nexus', color: 'yellow', windowId: 1, collapsed: false }],
    [4, { id: 4, color: 'yellow', windowId: 1, collapsed: false }],
  ]);
  const tabs = new Map([1, 2, 3, 4, -1].map((groupId, i) => [i + 1, {
    id: i + 1, groupId, windowId: 1, index: i, pinned: false,
    title: `Fixture ${i + 1}`, url: 'about:blank',
  }]));
  const messages = [];
  const debuggerTabs = new Set();
  let badge;
  let nextTab = 6;
  const noop = () => {};
  function signal() {
    const listeners = [];
    return {
      addListener: (fn) => listeners.push(fn),
      fire: (...args) => Promise.all(listeners.map((fn) => fn(...args))),
    };
  }
  const events = (names) => Object.fromEntries(names.split(' ').map((name) => [name, signal()]));
  function get(items, id) {
    if (!items.has(id)) throw new Error(`No such ID: ${id}`);
    return { ...items.get(id) };
  }
  const chrome = {
    tabs: {
      ...events('onCreated onUpdated onActivated onMoved onRemoved onReplaced onAttached onDetached onZoomChange'),
      get: async (id) => get(tabs, id),
      query: async ({ groupId }) => [...tabs.values()].filter((tab) => groupId === undefined || tab.groupId === groupId).map((tab) => ({ ...tab })),
      create: async (params) => {
        const tab = { id: nextTab++, groupId: -1, windowId: 1, index: nextTab, pinned: false, ...params };
        tabs.set(tab.id, tab);
        return { ...tab };
      },
      group: async ({ tabIds, groupId, createProperties }) => {
        if (groupId === undefined) {
          groupId = groups.size + 1;
          groups.set(groupId, { id: groupId, color: 'grey', collapsed: false, windowId: createProperties.windowId });
        }
        tabs.get(tabIds).groupId = groupId;
        return groupId;
      },
    },
    windows: {
      ...events('onCreated onRemoved onFocusChanged onBoundsChanged'),
      getLastFocused: async () => ({ id: 1 }),
      get: async () => ({ id: 1, tabs: await chrome.tabs.query({}) }),
      create: async () => ({ id: 1 }),
    },
    tabGroups: {
      ...events('onUpdated'),
      get: async (id) => get(groups, id),
      // Chromium's title filter accepts patterns. The extension must check the returned value.
      query: async () => [...groups.values()].map((group) => ({ ...group })),
      update: async (id, patch) => {
        Object.assign(groups.get(id), patch);
        return get(groups, id);
      },
    },
    debugger: {
      ...events('onEvent onDetach'),
      attach: async ({ tabId }) => { debuggerTabs.add(tabId); },
      detach: async ({ tabId }) => { debuggerTabs.delete(tabId); },
      sendCommand: async () => ({ fixture: true }),
    },
    runtime: {
      ...events('onStartup onInstalled'), getManifest: () => ({ version: '0' }),
      connectNative: () => ({ ...events('onMessage onDisconnect'), postMessage: (value) => messages.push(structuredClone(value)) }),
    },
    extension: { isAllowedFileSchemeAccess: async () => false },
    action: { ...events('onClicked'), setBadgeBackgroundColor: noop, setBadgeText: ({ text }) => { badge = text; }, setTitle: noop },
    alarms: { ...events('onAlarm'), create: noop },
  };
  const context = { chrome, navigator: { userAgent: '' }, setTimeout };
  runInNewContext(source, context, { filename: 'background.js' });
  context.setConnected(true);
  return {
    chrome, groups, tabs, messages, debuggerTabs, badge: () => badge,
    request: async (name, params = {}) => structuredClone(await context.handle(name, params)),
    changeGroup: async (id, patch) => {
      const updated = await chrome.tabGroups.update(id, patch);
      await chrome.tabGroups.onUpdated.fire(updated);
    },
    closeTab: async (id) => {
      tabs.delete(id);
      await chrome.tabs.onRemoved.fire(id, { windowId: 1 });
    },
  };
}

const ids = (items, key = 'tabId') => items.map((item) => item[key]);
const call = (request, api, ...args) => request('call', { api, args });
const readPage = (request, tabId) => request('cdp', { tabId, method: 'Runtime.evaluate', params: { expression: 'document.title' } });

test('only exact yellow Nexus groups grant access or appear in results', async () => {
  const { request } = browser();
  assert.deepEqual(ids(await request('tabs.list')), [1]);
  assert.deepEqual(ids(await call(request, 'tabs.query', {}), 'id'), [1]);
  assert.deepEqual(ids(await call(request, 'tabGroups.query', {}), 'id'), [1]);
  assert.deepEqual(ids((await call(request, 'windows.get', 1, { populate: true })).tabs, 'id'), [1]);
  for (const tabId of [2, 3, 4, 5]) {
    await assert.rejects(readPage(request, tabId), /not shared/);
    await assert.rejects(request('watch', { tabId }), /not shared/);
  }
  await assert.rejects(call(request, 'tabGroups.get', 2), /not Nexus/);
  await assert.rejects(call(request, 'tabs.create', { openerTabId: 2 }), /not shared/);
  await assert.rejects(call(request, 'windows.create', { tabId: 2 }), /not shared/);
  assert.deepEqual(await readPage(request, 1), { fixture: true });
});

test('explicit sharing and new tabs use a qualified group', async () => {
  const { request, tabs, groups } = browser();
  groups.get(1).color = 'blue';
  const created = await request('tabs.create', { url: 'about:blank' });
  const group = groups.get(tabs.get(created.tabId).groupId);
  assert.equal(group.title, 'Nexus');
  assert.equal(group.color, 'yellow');
  assert.deepEqual(ids(await request('tabs.list')), [created.tabId]);
});

test('changing a group revokes access, watching, and events, and restoring it works', async () => {
  const { request, chrome, changeGroup, closeTab, messages, debuggerTabs, badge, tabs } = browser();
  await request('subscribe', { events: ['tabs.onActivated', 'tabs.onRemoved', 'tabGroups.onUpdated'] });
  await readPage(request, 1);
  await request('watch', { tabId: 1 });
  assert.equal(badge(), 'REC');
  for (const [change, restore] of [[{ color: 'blue' }, { color: 'yellow' }], [{ title: 'Other' }, { title: 'Nexus' }]]) {
    messages.length = 0;
    await changeGroup(1, change);
    assert.equal(debuggerTabs.has(1), false);
    assert.equal(badge(), '');
    assert.deepEqual(ids(await request('tabs.list')), []);
    await assert.rejects(readPage(request, 1), /not shared/);
    await chrome.tabs.onActivated.fire({ tabId: 1, windowId: 1 });
    await chrome.debugger.onEvent.fire({ tabId: 1 }, 'Runtime.consoleAPICalled', {});
    assert.deepEqual(messages.filter((m) => m.type === 'event').map((m) => m.event), ['unshared']);
    await changeGroup(1, restore);
    assert.deepEqual(ids(await request('tabs.list')), [1]);
    await readPage(request, 1);
    await request('watch', { tabId: 1 });
  }
  messages.length = 0;
  tabs.get(1).groupId = -1;
  await chrome.tabs.onUpdated.fire(1, { groupId: -1 }, tabs.get(1));
  assert.deepEqual(messages.filter((m) => m.type === 'event').map((m) => m.event), ['unshared']);
  await closeTab(1);
  await closeTab(2);
  assert.equal(messages.some((m) => m.event === 'closed' || m.name === 'tabs.onRemoved'), false);
});

test('an in-flight CDP response cannot survive revocation and re-sharing', async () => {
  const { request, chrome, changeGroup } = browser();
  let finish;
  const sent = new Promise((resolve) => {
    chrome.debugger.sendCommand = () => new Promise((done) => { finish = done; resolve(); });
  });
  const pending = readPage(request, 1);
  await sent;
  await changeGroup(1, { color: 'blue' });
  await changeGroup(1, { color: 'yellow' });
  finish({ fixture: true });
  await assert.rejects(pending, /not shared/);
});

test('closing a known shared tab preserves both cleanup events', async () => {
  const { request, closeTab, messages } = browser();
  await request('subscribe', { events: ['tabs.onRemoved'] });
  await request('tabs.list');
  await closeTab(1);
  assert.equal(messages.filter((m) => m.event === 'closed' && m.tabId === 1).length, 1);
  assert.equal(messages.filter((m) => m.name === 'tabs.onRemoved' && m.args[0] === 1).length, 1);
});
