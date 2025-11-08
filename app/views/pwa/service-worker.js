// Add a service worker for processing Web Push notifications:
//
// self.addEventListener("push", async (event) => {
//   const { title, options } = await event.data.json()
//   event.waitUntil(self.registration.showNotification(title, options))
// })
//
// self.addEventListener("notificationclick", function(event) {
//   event.notification.close()
//   event.waitUntil(
//     clients.matchAll({ type: "window" }).then((clientList) => {
//       for (let i = 0; i < clientList.length; i++) {
//         let client = clientList[i]
//         let clientPath = (new URL(client.url)).pathname
//
//         if (clientPath == event.notification.data.path && "focus" in client) {
//           return client.focus()
//         }
//       }
//
//       if (clients.openWindow) {
//         return clients.openWindow(event.notification.data.path)
//       }
//     })
//   )
// })

function isCacheable(request) {
	return request.method === "GET" && request.headers.get("Accept") === "application/json";
}

async function networkFirst(request) {
	try {
		const networkResponse = await fetch(request);
		if (networkResponse.ok) {
			const cache = await caches.open("ftdbCache");
			cache.put(request, networkResponse.clone());
		}
		return networkResponse;
	} catch (error) {
		let cachedResponse;
		if (error.name === "TypeError") {
			cachedResponse = await caches.match(request);
		}
		return cachedResponse || Response.error();
	}
}

self.addEventListener("fetch", (event) => {
	if (isCacheable(event.request)) {
		event.respondWith(networkFirst(event.request));
	}
});
