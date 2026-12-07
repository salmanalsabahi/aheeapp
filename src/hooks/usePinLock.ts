import { useCallback, useState } from 'react';
import { generateSalt, hashPin } from '../utils/security';

const PIN_STORAGE_KEY = 'wathaiqi:pin-config:v1';

interface StoredPinConfig {
  salt: string;
  hash: string;
  updatedAt: string;
}

function readStoredPin(): StoredPinConfig | null {
  try {
    const raw = localStorage.getItem(PIN_STORAGE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw);
    if (
      parsed &&
      typeof parsed.salt === 'string' &&
      typeof parsed.hash === 'string'
    ) {
      return parsed;
    }
    return null;
  } catch {
    return null;
  }
}

export function usePinLock() {
  const [config, setConfig] = useState<StoredPinConfig | null>(readStoredPin);
  // Memory-only unlock state: reloads re-lock automatically when PIN is enabled
  const [isUnlocked, setIsUnlocked] = useState<boolean>(() => !readStoredPin());

  const hasPin = Boolean(config);
  const isLocked = hasPin && !isUnlocked;

  const setPin = useCallback(async (newPin: string): Promise<boolean> => {
    const clean = newPin.trim();
    if (!/^\d{4,6}$/.test(clean)) return false;
    const salt = generateSalt();
    const hash = await hashPin(clean, salt);
    const next: StoredPinConfig = {
      salt,
      hash,
      updatedAt: new Date().toISOString(),
    };
    localStorage.setItem(PIN_STORAGE_KEY, JSON.stringify(next));
    setConfig(next);
    setIsUnlocked(true);
    return true;
  }, []);

  const verifyAndUnlock = useCallback(
    async (candidatePin: string): Promise<boolean> => {
      if (!config) {
        setIsUnlocked(true);
        return true;
      }
      const hashed = await hashPin(candidatePin.trim(), config.salt);
      if (hashed === config.hash) {
        setIsUnlocked(true);
        return true;
      }
      return false;
    },
    [config]
  );

  const removePin = useCallback(() => {
    localStorage.removeItem(PIN_STORAGE_KEY);
    setConfig(null);
    setIsUnlocked(true);
  }, []);

  const lockNow = useCallback(() => {
    if (config) {
      setIsUnlocked(false);
    }
  }, [config]);

  return {
    hasPin,
    isLocked,
    setPin,
    verifyAndUnlock,
    removePin,
    lockNow,
  };
}
