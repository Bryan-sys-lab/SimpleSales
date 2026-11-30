import type { Metadata, Viewport } from 'next';
import './globals.css';
import { AppProviders } from '@/components/app-providers';
import { ThemeProvider } from '@/components/theme-provider';
import { ServiceWorkerRegistrar } from '@/components/sw-registrar';
import { ToastProvider } from '@/components/toast-provider';
import { InstallAppPrompt } from '@/components/install-app-prompt';

export const metadata: Metadata = {
  title: 'SimplerAnalytics',
  description: 'Analytics and administration platform for shops',
  applicationName: 'SimplerAnalytics',
  appleWebApp: {
    capable: true,
    statusBarStyle: 'default',
    title: 'SimplerAnalytics',
  },
  formatDetection: { telephone: false },
  other: { 'mobile-web-app-capable': 'yes' },
  icons: {
    icon: '/icon.svg',
    apple: '/simpler-analytics-app-icon.webp',
  },
  manifest: '/manifest.webmanifest',
};

export const viewport: Viewport = {
  colorScheme: 'light dark',
  themeColor: '#07140e',
  width: 'device-width',
  initialScale: 1,
  maximumScale: 5,
  userScalable: true,
  viewportFit: 'cover',
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en" className="font-sans" data-scroll-behavior="smooth">
      <body className="antialiased">
        <ThemeProvider>
          <ToastProvider>
            <AppProviders>{children}</AppProviders>
            <InstallAppPrompt />
          </ToastProvider>
        </ThemeProvider>
        <ServiceWorkerRegistrar />
      </body>
    </html>
  );
}
