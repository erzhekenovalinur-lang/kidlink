import { PHASE_PRODUCTION_BUILD } from 'next/constants.js';

const REQUIRED_ENV = [
  'NEXT_PUBLIC_FIREBASE_API_KEY',
  'NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN',
  'NEXT_PUBLIC_FIREBASE_PROJECT_ID',
  'NEXT_PUBLIC_FIREBASE_APP_ID',
];

/** Статический экспорт: сайт целиком в браузере, хостится на Firebase Hosting (Spark). */
export default function config(phase) {
  if (phase === PHASE_PRODUCTION_BUILD) {
    // Без ключей пререндер падает с невнятным auth/invalid-api-key: говорим прямо, чего не хватает.
    const missing = REQUIRED_ENV.filter((k) => !process.env[k]);
    if (missing.length) {
      throw new Error(
        `Не заданы переменные окружения: ${missing.join(', ')}. ` +
          'Скопируйте web/.env.local.example в web/.env.local и впишите ключи веб-приложения Firebase.',
      );
    }
  }
  return {
    output: 'export',
    trailingSlash: true,
    images: { unoptimized: true },
  };
}
