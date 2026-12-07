import React, { useState } from 'react';
import { CheckCircle2, Download, Share, Smartphone } from 'lucide-react';
import { usePWAInstall } from '../hooks/usePWAInstall';

interface PWAInstallButtonProps {
  variant?: 'compact' | 'card';
  onToast?: (message: string) => void;
}

export const PWAInstallButton: React.FC<PWAInstallButtonProps> = ({
  variant = 'compact',
  onToast,
}) => {
  const { canPrompt, isInstalled, isIOS, promptInstall } = usePWAInstall();
  const [showIOSGuide, setShowIOSGuide] = useState(false);

  const handleClick = async () => {
    if (canPrompt) {
      const accepted = await promptInstall();
      if (accepted) {
        onToast?.('تم بدء تثبيت تطبيق وثائقي على جهازك.');
      }
      return;
    }
    setShowIOSGuide((prev) => !prev);
  };

  if (variant === 'compact') {
    if (isInstalled) return null;
    if (!canPrompt && !isIOS) return null;

    return (
      <div className="space-y-2">
        <button
          type="button"
          onClick={handleClick}
          className="flex w-full items-center justify-center gap-2 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-xs font-semibold text-[var(--text-primary)] transition-colors hover:border-[var(--accent-primary)] hover:text-[var(--accent-primary)]"
        >
          <Smartphone className="h-3.5 w-3.5" />
          تثبيت التطبيق على الجهاز
        </button>
        {showIOSGuide && (
          <p className="rounded-lg bg-[var(--bg-subtle)] p-2.5 text-[11px] leading-relaxed text-[var(--text-secondary)]">
            في متصفح Safari اضغط زر المشاركة <Share className="inline h-3 w-3" /> ثم اختر{' '}
            <strong>إضافة إلى الشاشة الرئيسية</strong>.
          </p>
        )}
      </div>
    );
  }

  return (
    <section className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-5">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div className="flex items-start gap-3">
          <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-[var(--accent-primary-soft)] text-[var(--accent-primary)]">
            <Smartphone className="h-5 w-5" />
          </div>
          <div>
            <h2 className="text-sm font-bold text-[var(--text-primary)]">
              تثبيت «وثائقي» كتطبيق مستقل (PWA)
            </h2>
            <p className="mt-0.5 text-xs text-[var(--text-muted)]">
              يعمل بدون إنترنت وبسرعة فائقة مباشرة من الشاشة الرئيسية لجوالك أو جهازك.
            </p>
          </div>
        </div>

        {isInstalled ? (
          <span className="inline-flex items-center gap-1.5 text-xs font-semibold text-[var(--status-safe)]">
            <CheckCircle2 className="h-4 w-4" />
            التطبيق مثبّت بالفعل
          </span>
        ) : (
          <button
            type="button"
            onClick={handleClick}
            className="inline-flex shrink-0 items-center gap-1.5 rounded-lg bg-[var(--accent-primary)] px-4 py-2 text-xs font-semibold text-white hover:bg-[var(--accent-primary-hover)]"
          >
            <Download className="h-3.5 w-3.5" />
            {canPrompt ? 'تثبيت الآن' : 'طريقة التثبيت'}
          </button>
        )}
      </div>

      {showIOSGuide && !isInstalled && (
        <div className="mt-3 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] p-3 text-xs leading-relaxed text-[var(--text-secondary)]">
          {isIOS
            ? 'على آيفون وآيباد: افتح الصفحة في Safari ثم اضغط أيقونة المشاركة بالأسفل واختر «إضافة إلى الشاشة الرئيسية».'
            : 'من شريط العنوان في المتصفح اضغط أيقونة التثبيت أو قائمة المتصفح ثم اختر «تثبيت التطبيق».'}
        </div>
      )}
    </section>
  );
};
