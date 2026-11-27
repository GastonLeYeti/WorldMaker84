import { useEffect, useState } from "react"
import { createConsumer } from "@rails/actioncable"

// Subscribes to the receive-only DemoChannel while the component is mounted.
// Returns the connection status ("connecting", "connected", "disconnected")
// and the last message pushed by the server (null before any). The browser
// never sends anything on this channel.
export function useDemoChannel(createCable = createConsumer) {
  const [status, setStatus] = useState("connecting")
  const [message, setMessage] = useState(null)

  useEffect(() => {
    const consumer = createCable()
    consumer.subscriptions.create("DemoChannel", {
      connected: () => setStatus("connected"),
      disconnected: () => setStatus("disconnected"),
      received: (data) => setMessage(data.message),
    })
    return () => consumer.disconnect()
  }, [createCable])

  return { status, message }
}
