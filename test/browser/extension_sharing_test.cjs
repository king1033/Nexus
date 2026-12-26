const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { resolve } = require('node:path');
const { test } = require('node:test');
const { runInNewContext } = require('node:vm');

const source = readFileSync(resolve(__dirname, '../../browser_extension/background.js'), 'utf8');

function fakeIndexedDB(store = new Map()) {
  return {
    store,
    open: () => {
      const request = {};
      setTimeout(() => {
        const db = {
          objectStoreNames: { contains: () => true },
          close: () => {},
          transaction: () => {
            const tx = {};
            tx.objectStore = () => ({
              get: (key) => {
                const get = { onsuccess: null, onerror: null };
                setTimeout(() => {
                  get.result = store.get(key);
                  get.onsuccess?.();
                  setTimeout(() => tx.oncomplete?.(), 0);
                }, 0);
                return get;
              },
              put: (value, key) => store.set(key, value),
            });
            return tx;
          },
        };
        request.result = db;
        request.onupgradeneeded?.();
        request.onsuccess?.();
      }, 0);
      return request;
    },
  };
}

function fakeCrypto() {
  let seed = 1;
  return {
    getRandomValues: (bytes) => {
      for (let i = 0; i < bytes.length; i++) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        bytes[i] = seed & 0xff;
      }
      return bytes;
    },
  };
}

function browser({ extraGroups = [], extraTabs = [], indexedDB, crypto } = {}) {
  const groups = new Map([
    [1, { id: 1, title: 'Nexus', color: 'yellow', windowId: 1, collapsed: false }],
    [2, { id: 2, title: 'Nexus', color: 'blue', windowId: 1, collapsed: false }],
    [3, { id: 3, title: 'nexus', color: 'yellow', windowId: 1, collapsed: false }],
    [4, { id: 4, color: 'yellow', windowId: 1, collapsed: false }],
    ...extraGroups,
  ]);
  const tabs = new Map([1, 2, 3, 4, -1].map((groupId, i) => [i + 1, {
    id: i + 1, groupId, windowId: 1, index: i, pinned: false,
    title: `Fixture ${i + 1}`, url: 'about:blank',
  }]));
  for (const tab of extraTabs) tabs.set(tab.id, { ...tab });
  const messages = [];
  const debuggerTabs = new Set();
  const removeLog = [];
  let badge;
  let nextTab = Math.max(6, ...[...tabs.keys()].map((id) => id + 1));
  const noop = () => {};
  const pruneGroups = () => {
    for (const [id, group] of [...groups]) {
      if (![...tabs.values()].some((tab) => tab.groupId === id)) groups.delete(id);
    }
  };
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
        await Promise.resolve();
        if (groupId === undefined) {
          groupId = Math.max(0, ...groups.keys()) + 1;
          groups.set(groupId, { id: groupId, color: 'grey', collapsed: false, windowId: createProperties.windowId });
        }
        for (const tabId of Array.isArray(tabIds) ? tabIds : [tabIds]) {
          const tab = tabs.get(tabId);
          if (tab) tab.groupId = groupId;
        }
        pruneGroups();
        return groupId;
      },
      ungroup: async (tabIds) => {
        removeLog.push(['ungroup', ...[tabIds].map((id) => typeof id === 'object' ? id.tabId : id)]);
        for (const tabId of Array.isArray(tabIds) ? tabIds : [tabIds]) {
          const tab = tabs.get(tabId);
          if (tab) tab.groupId = -1;
        }
        pruneGroups();
      },
      remove: async (tabIds) => {
        removeLog.push(['remove', ...[tabIds].map((id) => typeof id === 'object' ? id.tabId : id)]);
        for (const tabId of Array.isArray(tabIds) ? tabIds : [tabIds]) {
          tabs.delete(tabId);
          await chrome.tabs.onRemoved.fire(tabId, { windowId: 1 });
        }
        pruneGroups();
      },
    },
    windows: {
      ...events('onCreated onRemoved onFocusChanged onBoundsChanged'),
      getLastFocused: async () => ({ id: 1 }),
      get: async () => ({ id: 1, tabs: await chrome.tabs.query({}) }),
      create: async () => ({ id: 1 }),
      remove: async (windowId) => {
        removeLog.push(['windows.remove', windowId]);
        for (const tab of [...tabs.values()].filter((t) => t.windowId === windowId)) {
          tabs.delete(tab.id);
          await chrome.tabs.onRemoved.fire(tab.id, { windowId });
        }
        await chrome.windows.onRemoved.fire(windowId);
      },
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
  const context = {
    chrome,
    navigator: { userAgent: '' },
    setTimeout,
    clearTimeout,
    ...(indexedDB ? { indexedDB } : {}),
    ...(crypto ? { crypto } : {}),
  };
  runInNewContext(source, context, { filename: 'background.js' });
  context.setConnected(true);
  return {
    chrome, groups, tabs, messages, debuggerTabs, removeLog, badge: () => badge,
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

test('tabs.close and call tabs.remove ungroup before removing without spurious unshared events', async () => {
  const { request, tabs, groups, messages, removeLog, debuggerTabs } = browser();
  await request('subscribe', { events: ['tabs.onRemoved'] });
  // Two more shared tabs keep the yellow Nexus group alive after closing one.
  const extraA = await request('tabs.create', { url: 'https://a.example' });
  const extraB = await request('tabs.create', { url: 'https://b.example' });
  await readPage(request, 1);
  assert.equal(debuggerTabs.has(1), true);
  await request('tabs.close', { tabId: 1 });
  assert.equal(tabs.has(1), false);
  assert.equal(removeLog[0][0], 'ungroup');
  assert.equal(removeLog[1][0], 'remove');
  assert.equal(groups.has(1), true, 'remaining shared tabs keep the group');
  assert.equal(messages.some((m) => m.event === 'unshared'), false);
  assert.equal(messages.filter((m) => m.event === 'closed' && m.tabId === 1).length, 1);
  assert.equal(messages.filter((m) => m.name === 'tabs.onRemoved' && m.args[0] === 1).length, 1);

  // call tabs.remove removes a shared tab the same way.
  removeLog.length = 0;
  await call(request, 'tabs.remove', extraA.tabId);
  assert.equal(tabs.has(extraA.tabId), false);
  assert.equal(removeLog[0][0], 'ungroup');
  assert.equal(removeLog[1][0], 'remove');
  assert.equal(groups.has(1), true);
  assert.deepEqual(ids(await request('tabs.list')), [extraB.tabId]);
});

test('duplicate yellow Nexus groups in one window are consolidated into the primary', async () => {
  const duplicate = { id: 5, title: 'Nexus', color: 'yellow', windowId: 1, collapsed: false };
  const { request, groups, tabs } = browser({
    extraGroups: [[5, duplicate]],
    extraTabs: [{ id: 9, groupId: 5, windowId: 1, index: 9, pinned: false, title: 'Dup', url: 'about:blank' }],
  });
  const created = await request('tabs.create', { url: 'about:blank' });
  assert.equal(groups.has(5), false, 'duplicate group was emptied and removed');
  assert.equal(tabs.get(9).groupId, 1);
  assert.equal(tabs.get(created.tabId).groupId, 1);
  assert.equal(tabs.get(created.tabId).groupId === 5, false);
  assert.deepEqual(ids(await request('tabs.list')).includes(9), true);
});

test('concurrent tab creation never races into multiple Nexus groups', async () => {
  const { request, groups, tabs } = browser();
  // Remove the existing shared group so both creations must start groups.
  groups.get(1).color = 'blue';
  const created = await Promise.all([
    request('tabs.create', { url: 'https://a.example' }),
    request('tabs.create', { url: 'https://b.example' }),
    call(request, 'tabs.create', { url: 'https://c.example' }),
  ]);
  const nexusGroups = [...groups.values()].filter((g) => g.title === 'Nexus' && g.color === 'yellow');
  assert.equal(nexusGroups.length, 1);
  const tabIds = created.map((item) => item.tabId);
  for (const id of tabIds) assert.equal(tabs.get(id).groupId, nexusGroups[0].id);
  assert.equal((await request('tabs.list')).length, 3);
});

test('a BaoCode-named yellow group beside Nexus is never shared or listed', async () => {
  const { request } = browser({
    extraGroups: [[6, { id: 6, title: 'BaoCode', color: 'yellow', windowId: 1, collapsed: false }]],
    extraTabs: [{ id: 10, groupId: 6, windowId: 1, index: 10, pinned: false, title: 'Other extension', url: 'about:blank' }],
  });
  assert.deepEqual(ids(await request('tabs.list')), [1]);
  await assert.rejects(readPage(request, 10), /not shared/);
  await assert.rejects(call(request, 'tabGroups.get', 6), /not Nexus/);
  // Nexus keeps working alongside the other extension's group.
  assert.deepEqual(await readPage(request, 1), { fixture: true });
});

test('hello carries a persisted profile token and a fresh probe per connect', async () => {
  const store = new Map();
  async function waitForHello(instance, label) {
    for (let waited = 0; waited < 1000; waited += 5) {
      const hello = instance.messages.find((m) => m.type === 'hello');
      if (hello) return hello;
      await new Promise((resolve) => setTimeout(resolve, 5));
    }
    assert.fail(`${label} hello sent`);
  }
  const first = browser({ indexedDB: fakeIndexedDB(store), crypto: fakeCrypto() });
  const hello1 = await waitForHello(first, 'first');
  assert.match(hello1.profileToken, /^[0-9a-f]{32}$/);
  assert.match(hello1.profileProbe, /^[0-9a-f]{32}$/);
  assert.notEqual(hello1.profileToken, hello1.profileProbe);

  // A cloned profile folder copies the persisted token: the next connect
  // keeps the same token but writes a different probe.
  const second = browser({ indexedDB: fakeIndexedDB(store), crypto: fakeCrypto() });
  const hello2 = await waitForHello(second, 'second');
  assert.equal(hello2.profileToken, hello1.profileToken);
  assert.notEqual(hello2.profileProbe, hello1.profileProbe);
});
