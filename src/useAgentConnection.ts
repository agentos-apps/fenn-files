import { useEffect, useState } from 'react'
import { AgentOSSubscribeConnectionStatus, type AgentOSEventHandler, type AgentOSSDK } from 'agentos-sdk-ts'
import { agentOSBundleId, createAgentOSClient } from './lib/agentos'
import { errorMessage } from './workspace'

type ConnectionState =
  | { status: 'connecting' }
  | { status: 'connected'; sdk: AgentOSSDK }
  | { status: 'disconnected'; error?: string }

const firstDelay = 1_000
const maxDelay = 30_000

export function useAgentConnection(enabled: boolean) {
  const [connection, setConnection] = useState<ConnectionState>({ status: 'disconnected' })
  const [attempt, setAttempt] = useState(0)
  const [events] = useState(() => new EventTarget())

  useEffect(() => {
    if (!enabled) return

    let sdk: AgentOSSDK
    try {
      sdk = createAgentOSClient()
    } catch (error) {
      setConnection({ status: 'disconnected', error: errorMessage(error) })
      return
    }

    let stopped = false
    const appEvents: AgentOSEventHandler = {
      async onWelcome() {},
      async onAppEvent(event) {
        if (!stopped) events.dispatchEvent(new CustomEvent(event.type, { detail: event.data }))
      },
      async onDone() {},
      async onError() {},
    }
    let registered = false
    let connectedAt: number | undefined
    let delay = firstDelay
    let retry: ReturnType<typeof setTimeout> | undefined

    function retryAfterDisconnect(error?: unknown) {
      if (stopped || retry !== undefined) return
      if (connectedAt !== undefined && Date.now() - connectedAt >= maxDelay) delay = firstDelay
      connectedAt = undefined
      setConnection({ status: 'disconnected', error: error === undefined ? undefined : errorMessage(error) })
      retry = setTimeout(() => {
        retry = undefined
        void connect()
      }, delay)
      delay = Math.min(delay * 2, maxDelay)
    }

    const unsubscribe = sdk.agentos.connectionEvents.subscribe((event) => {
      if (stopped) return
      if (event.status === AgentOSSubscribeConnectionStatus.connected) {
        connectedAt = Date.now()
        setConnection({ status: 'connected', sdk })
      } else if (event.status === AgentOSSubscribeConnectionStatus.disconnected) {
        retryAfterDisconnect(event.error)
      }
    })

    async function connect() {
      setConnection({ status: 'connecting' })
      try {
        if (!registered) {
          await sdk.agentos.registerBundle({ bundleId: agentOSBundleId })
          registered = true
        }
        if (!stopped) await sdk.agentos.subscribe(appEvents, { autoReconnect: false })
      } catch (error) {
        retryAfterDisconnect(error)
      } finally {
        // The SDK can finish opening a subscription after disposal has started.
        if (stopped) void sdk.dispose()
      }
    }

    void connect()
    return () => {
      stopped = true
      clearTimeout(retry)
      unsubscribe()
      void sdk.dispose()
    }
  }, [enabled, attempt, events])

  return { connection, events, reconnect: () => setAttempt((previous) => previous + 1) }
}

export type AgentConnection = ReturnType<typeof useAgentConnection>['connection']
