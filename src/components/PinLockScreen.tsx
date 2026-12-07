import React, { useState } from 'react';
import { Lock, ShieldCheck } from 'lucide-react';

interface PinLockScreenProps {
  onVerify: (pin: string) => Promise<boolean>;
}

export const PinLockScreen: React.FC<PinLockScreenProps> = ({ onVerify }) => {
  const [pin, setPin] = useState('');
  const [error, setError] = useState('');
  const [checking, setChecking] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!pin.trim()) return;
    setChecking(true);
    setError('');
    const ok = await onVerify(pin);
    setChecking(false);
    if (!ok) {
      setError('رمز القفل غير صحيح. حاول مرة أخرى.');
      setPin('');
    }
  };

  return (
    <div className="flex min-h-screen items-center justify-center bg-[var(--bg-canvas)] p-4">
      <div className="w-full max-w-sm rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-6 text-center shadow-lg">
        <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-xl bg-[var(--accent-primary-soft)] text-[var(--accent-primary)]">
          <ShieldCheck className="h-6 w-6" />
        </div>
        <h1 className="mt-4 text-lg font-bold text-[var(--text-primary)]">
          وثائقي محمي بقفل الخصوصية
        </h1>
        <p className="mt-1 text-xs text-[var(--text-muted)]">
          أدخل رمز الـ PIN المحلي لعرض وثائقك والتزاماتك.
        </p>

        <form onSubmit={handleSubmit} className="mt-5 space-y-3">
          <input
            type="password"
            inputMode="numeric"
            autoFocus
            maxLength={6}
            value={pin}
            onChange={(e) => setPin(e.target.value.replace(/\D/g, ''))}
            placeholder="••••"
            className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-4 py-3 text-center font-mono text-xl tracking-[0.5em] text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
          />
          {error && (
            <p className="text-xs font-semibold text-[var(--status-danger)]">
              {error}
            </p>
          )}
          <button
            type="submit"
            disabled={checking || pin.length < 4}
            className="inline-flex w-full items-center justify-center gap-2 rounded-xl bg-[var(--accent-primary)] px-4 py-2.5 text-sm font-semibold text-white hover:bg-[var(--accent-primary-hover)] disabled:opacity-50"
          >
            <Lock className="h-4 w-4" />
            {checking ? 'جارٍ التحقق...' : 'فتح السجل'}
          </button>
        </form>
      </div>
    </div>
  );
};
