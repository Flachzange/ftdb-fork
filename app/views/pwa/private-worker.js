// Authenticated responses must never be replayed across local accounts.
self.addEventListener("install", event => event.waitUntil(self.skipWaiting()));
self.addEventListener("activate", event => {
  event.waitUntil(Promise.all([caches.delete("ftdbCache"), caches.delete("ftdbPublicCache"), self.clients.claim()]));
});
