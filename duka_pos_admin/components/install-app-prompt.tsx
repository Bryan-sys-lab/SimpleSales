'use client';

import { useEffect, useRef, useState } from 'react';

interface BeforeInstallPromptEvent extends Event {
  prompt: () => Promise<void>;
  userChoice: Promise<{ outcome: 'accepted' | 'dismissed'; platform: string }>;
}

interface NavigatorWithInstall extends Navigator {
  install?: () => Promise<void>;
}

const dismissalStorageKey = 'simpler-analytics-install-dismissed-until';
const dismissalDurationMs = 7 * 24 * 60 * 60 * 1000;

function isInstalled() {
  return window.matchMedia('(display-mode: standalone)').matches;
}

function wasRecentlyDismissed() {
  try {
    const dismissedUntil = Number(localStorage.getItem(dismissalStorageKey));
    return Number.isFinite(dismissedUntil) && dismissedUntil > Date.now();
  } catch (error) {
    console.error('Unable to read the install prompt dismissal setting.', error);
    return false;
  }
}

function rememberDismissal() {
  try {
    localStorage.setItem(
      dismissalStorageKey,
      String(Date.now() + dismissalDurationMs),
    );
  } catch (error) {
    console.error('Unable to save the install prompt dismissal setting.', error);
  }
}

export function InstallAppPrompt() {
  const dialogRef = useRef<HTMLDialogElement>(null);
  const installPromptRef = useRef<BeforeInstallPromptEvent | null>(null);
  const installInProgressRef = useRef(false);
  const [installAvailable, setInstallAvailable] = useState(false);
  const [installing, setInstalling] = useState(false);
  const [installError, setInstallError] = useState<string | null>(null);

  useEffect(() => {
    const dialog = dialogRef.current;
    const showDialog = () => {
      if (isInstalled() || wasRecentlyDismissed()) return false;
      setInstallAvailable(true);
      if (dialog && !dialog.open) dialog.showModal();
      return true;
    };

    const onBeforeInstallPrompt = (event: Event) => {
      event.preventDefault();
      if (!showDialog()) return;
      installPromptRef.current = event as BeforeInstallPromptEvent;
    };

    const onInstalled = () => {
      installPromptRef.current = null;
      setInstallAvailable(false);
      if (dialog?.open) dialog.close('installed');
    };

    const onDialogClose = () => {
      if (!dialog) return;
      if (dialog.returnValue !== 'installed') rememberDismissal();
      dialog.returnValue = '';
      installPromptRef.current = null;
      setInstallAvailable(false);
    };

    const supportsWebInstall =
      typeof (navigator as NavigatorWithInstall).install === 'function';

    dialog?.addEventListener('close', onDialogClose);
    window.addEventListener('beforeinstallprompt', onBeforeInstallPrompt);
    window.addEventListener('appinstalled', onInstalled);
    if (supportsWebInstall) showDialog();

    return () => {
      dialog?.removeEventListener('close', onDialogClose);
      window.removeEventListener('beforeinstallprompt', onBeforeInstallPrompt);
      window.removeEventListener('appinstalled', onInstalled);
    };
  }, []);

  async function installApp() {
    if (installInProgressRef.current) return;
    installInProgressRef.current = true;
    setInstalling(true);
    setInstallError(null);

    const install = (navigator as NavigatorWithInstall).install;
    const prompt = installPromptRef.current;
    try {
      if (typeof install === 'function') {
        await install.call(navigator);
        dialogRef.current?.close('installed');
      } else if (prompt) {
        installPromptRef.current = null;
        await prompt.prompt();
        const { outcome } = await prompt.userChoice;
        dialogRef.current?.close(
          outcome === 'accepted' ? 'installed' : 'dismissed',
        );
      }
    } catch (error) {
      const wasAborted =
        error instanceof DOMException && error.name === 'AbortError';
      setInstallError(
        wasAborted
          ? 'Installation was canceled or could not complete.'
          : 'Installation could not start. Try again from your browser menu.',
      );
      if (!wasAborted) {
        console.error('Unable to install the Admin app.', error);
        setInstallAvailable(false);
      }
    } finally {
      installInProgressRef.current = false;
      setInstalling(false);
    }
  }

  return (
    <dialog
      ref={dialogRef}
      className="app-install-dialog card"
      aria-labelledby="install-app-title"
    >
      <div className="space-y-5 p-6">
        <div className="space-y-2">
          <p className="text-sm font-semibold uppercase tracking-wide text-accent-700 dark:text-electric-300">
            SimplerAnalytics
          </p>
          <h1
            id="install-app-title"
            className="text-xl font-semibold text-base-900 dark:text-base-100"
          >
            Install the Admin app
          </h1>
          <p className="text-sm text-base-600 dark:text-base-300">
            Add the Admin app to your device for quick, app-like access to your
            shop management tools.
          </p>
        </div>
        {installError && (
          <p className="text-sm text-coral-700 dark:text-coral-300" role="status">
            {installError}
          </p>
        )}
        <div className="flex flex-wrap justify-end gap-3">
          <form method="dialog">
            <button className="button-secondary" value="dismiss">
              Not now
            </button>
          </form>
          {installAvailable && (
            <button
              className="button-primary"
              type="button"
              aria-disabled={installing}
              autoFocus
              onClick={() => void installApp()}
            >
              {installing ? 'Opening install prompt…' : 'Install app'}
            </button>
          )}
        </div>
      </div>
    </dialog>
  );
}
