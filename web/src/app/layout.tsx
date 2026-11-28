import type { Metadata, Viewport } from 'next';
import { Nunito } from 'next/font/google';
import type { ReactNode } from 'react';
import { AuthProvider } from '@/lib/auth';
import './globals.css';

// Шрифт скачивается при сборке и раздаётся с нашего же хостинга (без запросов к Google у посетителя).
const nunito = Nunito({ subsets: ['latin', 'cyrillic'], weight: ['400', '600', '700', '800'], variable: '--font-body', display: 'swap' });

export const metadata: Metadata = {
  title: { default: 'KidLink: слышит опасность, но не подслушивает', template: '%s · KidLink' },
  description: 'Телефон ребёнка сам распознаёт крик, плач, звон стекла или сирену и сообщает родителю. Звук не записывается и не покидает телефон.',
};

export const viewport: Viewport = {
  themeColor: [{ media: '(prefers-color-scheme: light)', color: '#FBF7F2' }, { media: '(prefers-color-scheme: dark)', color: '#0F1716' }],
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="ru" className={nunito.variable}>
      <body><AuthProvider>{children}</AuthProvider></body>
    </html>
  );
}
