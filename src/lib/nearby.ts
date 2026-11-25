import {
  ApiError,
  type AgentOSSDK,
  type PeerDevice,
  type TransferFileInfo,
  type TransferSession,
} from 'agentos-sdk-ts'

export type NearbyDevice = Pick<PeerDevice, 'deviceId' | 'name' | 'deviceName' | 'deviceType' | 'online'>
export type NearbySnapshot =
  | { state: 'ready'; peers: NearbyDevice[] }
  | { state: 'disabled' | 'unsupported' }

export async function nearbyRecipients(sdk: AgentOSSDK, signal: AbortSignal): Promise<NearbySnapshot> {
  try {
    const self = await sdk.discoverykit.getSelf()
    // Older Gateways include an app-registration flag and use the same send route for app delivery.
    if ('registered' in self) return { state: 'unsupported' }
    if (!self.nearbyTransferEnabled) return { state: 'disabled' }
    if (signal.aborted) throw new DOMException('Discovery closed', 'AbortError')
    const online = new Map<string, NearbyDevice>()
    for (const device of await sdk.discoverykit.getPeers()) {
      if ('apps' in device) return { state: 'unsupported' }
      if (device.online && device.deviceId && device.deviceId !== self.deviceId) {
        online.set(device.deviceId, device)
      }
    }
    return { state: 'ready', peers: [...online.values()] }
  } catch (error) {
    if (error instanceof ApiError && [404, 405, 501].includes(error.status)) return { state: 'unsupported' }
    throw error
  }
}

export async function resolveNearbySession(
  sdk: AgentOSSDK,
  previous: TransferSession[] | null,
  response: TransferSession,
  targetDeviceId: string,
  files: TransferFileInfo[],
) {
  if (!previous) return
  const existingIds = new Set(previous.map((session) => session.transferId))
  const matches = (session: TransferSession) =>
    session.transferId &&
    session.transferId !== 'tf-pending' &&
    !existingIds.has(session.transferId) &&
    session.targetDeviceId === targetDeviceId &&
    session.files.length === files.length &&
    session.files.every((file, index) =>
      file.filePath === files[index].filePath && file.fileName === files[index].fileName && file.size === files[index].size,
    )
  if (matches(response)) return response

  // The Gateway can answer with a placeholder or a previous transfer to the same device.
  // Only associate a newly listed, unambiguous session, and never submit again here.
  for (let attempt = 0; attempt < 8; attempt++) {
    await new Promise((resolve) => setTimeout(resolve, 300))
    const sessions = await sdk.transferkit.listTransfers().catch(() => [])
    const candidates = sessions.filter(matches)
    if (candidates.length === 1) return candidates[0]
    if (candidates.length > 1) return
  }
}
