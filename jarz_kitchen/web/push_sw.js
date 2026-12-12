// Service worker of the Jarz Kitchen web app: web push only (no offline caching, no fetch handler).
// Registered by the jkPush bridge in index.html at the app's own scope (<base href>, i.e. /kitchen/), because on iPhone a
// push subscription belongs to the service worker that controls the installed app's scope.
// Flutter's own flutter_service_worker.js is not registered in this build (see web/flutter_bootstrap.js).
'use strict';

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

function parsePayload(event) {
  let d = {};
  try {
    d = event.data ? event.data.json() : {};
  } catch (_) {
    try {
      d = { body: event.data.text() };
    } catch (_) { /* empty */ }
  }
  return d || {};
}

self.addEventListener('push', (event) => {
  const d = parsePayload(event);
  // Safari requires every push to show a notification (userVisibleOnly), so always show one.
  const title = d.title || 'Jarz Kitchen';
  const options = {
    body: d.body || '',
    icon: new URL('icons/Icon-192.png', self.registration.scope).href,
    badge: new URL('icons/Icon-192.png', self.registration.scope).href,
    tag: d.tag || undefined,
    data: { url: d.url || '#/' },
  };
  event.waitUntil(self.registration.showNotification(title, options));
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const target = new URL((event.notification.data && event.notification.data.url) || '#/', self.registration.scope);
  event.waitUntil((async () => {
    const all = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    const mine = all.filter((c) => c.url.startsWith(self.registration.scope));
    for (const c of mine) {
      try {
        await c.focus();
        // Hash routing: the page listens for this message and sets location.hash (see index.html).
        c.postMessage({ type: 'jk-nav', hash: target.hash || '#/' });
        return;
      } catch (_) { /* try the next client */ }
    }
    if (self.clients.openWindow) await self.clients.openWindow(target.href);
  })());
});
