// Offline doubles for the Lookbook previews: a preview never opens a socket
// nor reaches the network. The Rails preview describes, in JSON, what the
// cable would broadcast and what the server would answer.

// Cable double: delivers +messages+ to every subscription once it exists, as
// the server would after the subscription is confirmed. Nothing is sent back.
export function buildCable(messages = []) {
  return () => ({
    subscriptions: {
      create: (_identifier, handlers) => {
        const timer = setTimeout(() => {
          handlers.connected?.()
          messages.forEach((message) => handlers.received?.(message))
        }, 0)
        return { unsubscribe: () => clearTimeout(timer) }
      },
    },
    disconnect: () => {},
  })
}

// Path of +input+ without its query string.
function pathOf(input) {
  return new URL(String(input), document.baseURI).pathname
}

// First route of +routes+ that answers a call of this +method+ on this +path+.
function findRoute(routes, method, path) {
  return routes.find((route) => route.path === path && (route.method ?? "GET") === method)
}

// Response double: `status`, JSON `body`; `pending` never answers (loading state).
function respond(route) {
  if (route?.pending) return new Promise(() => {})
  const status = route?.status ?? 404
  return Promise.resolve(new Response(JSON.stringify(route?.body ?? {}), { status, headers: { "Content-Type": "application/json" } }))
}

// Replaces window.fetch by a double that answers from +routes+
// (`{ path, method?, status, body, pending? }`) and answers 404 elsewhere.
export function installFetch(routes = []) {
  window.fetch = (input, init = {}) => respond(findRoute(routes, (init.method ?? "GET").toUpperCase(), pathOf(input)))
}
