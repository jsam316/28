/// <reference types="vite/client" />
/// <reference types="vite-plugin-pwa/react" />

// Build stamp injected by vite.config.ts (see `define`).
declare const __APP_VERSION__: string
declare const __BUILD_SHA__: string
declare const __BUILD_DATE__: string
// True only in the iOS app's build (`vite build --mode ios`).
declare const __IOS_APP__: boolean
