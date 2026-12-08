const shared = '/apps/shared/'
export const sdk = await import(/* @vite-ignore */ shared + 'plugin-sdk.js')
const { createAdminApi } = await import(/* @vite-ignore */ shared + 'admin-api.js')
export const api = createAdminApi({ baseUrl: new URL('/admin', location.href).href })
