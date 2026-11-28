import { initializeApp, getApps, getApp } from 'firebase/app';
import { initializeAppCheck, ReCaptchaV3Provider } from 'firebase/app-check';
import { connectAuthEmulator, getAuth } from 'firebase/auth';
import { connectFirestoreEmulator, getFirestore } from 'firebase/firestore';

const config = {
  apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY,
  authDomain: process.env.NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN,
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID,
  appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID,
};

export const app = getApps().length ? getApp() : initializeApp(config);

if (typeof window !== 'undefined' && process.env.NEXT_PUBLIC_APPCHECK_SITE_KEY) {
  try {
    initializeAppCheck(app, {
      provider: new ReCaptchaV3Provider(process.env.NEXT_PUBLIC_APPCHECK_SITE_KEY),
      isTokenAutoRefreshEnabled: true,
    });
  } catch {
    // уже инициализирован (hot reload)
  }
}

export const auth = getAuth(app);
export const db = getFirestore(app);

/** Проект `demo-…` существует только в Firebase Emulator Suite: тогда работаем с ним (см. README, «Локальный режим»). */
export const usesLocalEmulator = (config.projectId ?? '').startsWith('demo-');

const g = globalThis as { __kidlinkEmulatorConnected?: boolean };
if (usesLocalEmulator && !g.__kidlinkEmulatorConnected) {
  g.__kidlinkEmulatorConnected = true; // hot reload не должен подключать повторно
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', { disableWarnings: true });
  connectFirestoreEmulator(db, '127.0.0.1', 8080);
}
