import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import './index.css'
import './theme.css'
import App from './App.tsx'
import { loadNativeStorage } from './utils/storage'

function render() {
  createRoot(document.getElementById('root')!).render(
    <StrictMode>
      <App />
    </StrictMode>,
  )
}

if (__IOS_APP__) {
  void loadNativeStorage().then(render)
} else {
  render()
}
