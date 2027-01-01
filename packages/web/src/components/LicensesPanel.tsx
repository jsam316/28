import { useEffect, useRef } from 'react';
// The library licenses are read from the installed packages, so they always
// match the versions that ship. Relative paths, because some packages do not
// export their LICENSE file.
import react from '../../../../node_modules/react/LICENSE?raw';
import socketIo from '../../../../node_modules/socket.io-client/LICENSE?raw';
import componentEmitter from '../../../../node_modules/@socket.io/component-emitter/LICENSE?raw';
import capacitor from '../../../../node_modules/@capacitor/core/LICENSE?raw';
import capacitorPlugins from '../../../../node_modules/@capacitor/app/LICENSE?raw';
import workbox from '../../../../node_modules/workbox-window/LICENSE?raw';
import pwa from '../../../../node_modules/vite-plugin-pwa/LICENSE?raw';
// Vite's own LICENSE file also covers its build tools, which do not ship.
import vite from '../assets/licenses/vite.txt?raw';
import fraunces from '../assets/fonts/OFL-Fraunces.txt?raw';
import { APP_NAME } from '../utils/appName';

interface LicensesPanelProps {
  onClose: () => void;
}

// Everything third-party in the built app. When a runtime dependency is added,
// add its license here: MIT and the OFL both require the notice to be included.
const NOTICES = [
  { name: 'Fraunces', use: 'Display font', license: 'SIL Open Font License 1.1', text: fraunces },
  { name: 'React', use: 'react, react-dom, scheduler', license: 'MIT', text: react },
  {
    name: 'Socket.IO',
    use: 'socket.io-client, socket.io-parser, engine.io-client, engine.io-parser',
    license: 'MIT',
    text: socketIo,
  },
  { name: 'Component Emitter', use: '@socket.io/component-emitter', license: 'MIT', text: componentEmitter },
  // The website works offline through a service worker; the iOS app has its
  // pages built in and runs inside Capacitor instead.
  ...(__IOS_APP__
    ? [
        { name: 'Capacitor', use: '@capacitor/core, ios', license: 'MIT', text: capacitor },
        { name: 'Capacitor plugins', use: '@capacitor/app, haptics, preferences, share', license: 'MIT', text: capacitorPlugins },
      ]
    : [
        { name: 'Workbox', use: 'Offline play', license: 'MIT', text: workbox },
        { name: 'Vite PWA', use: 'App updates', license: 'MIT', text: pwa },
      ]),
  { name: 'Vite', use: 'Module loading', license: 'MIT', text: vite },
];

export function LicensesPanel({ onClose }: LicensesPanelProps) {
  const closeRef = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    closeRef.current?.focus();
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);

  return (
    <div className="overlay" onClick={onClose}>
      <div
        className="overlay-card rules-card"
        role="dialog"
        aria-modal="true"
        aria-labelledby="licenses-title"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="rules-header">
          <h2 id="licenses-title">Acknowledgements</h2>
          <button ref={closeRef} type="button" className="icon-btn" onClick={onClose} aria-label="Close acknowledgements">
            <span aria-hidden="true">✕</span>
          </button>
        </div>
        <div className="rules-body">
          <p>{APP_NAME} is built with the following open source work. Tap a name to read its license.</p>
          {NOTICES.map((n) => (
            <details key={n.name} className="license">
              <summary>
                <strong>{n.name}</strong> · {n.license}
                <span className="license-use">{n.use}</span>
              </summary>
              <pre>{n.text.trim()}</pre>
            </details>
          ))}
        </div>
      </div>
    </div>
  );
}
