import React, { useRef, useState } from 'react';
import {
  CalendarPlus,
  Database,
  Download,
  Lock,
  ShieldCheck,
  Trash2,
  Unlock,
  Upload,
} from 'lucide-react';
import { CURRENCIES } from '../data/presets';
import type { AppSettings, CurrencyCode } from '../types/document';
import { downloadTextFile } from '../utils/dates';
import { PWAInstallButton } from './PWAInstallButton';

interface SettingsViewProps {
  settings: AppSettings;
  documentsCount: number;
  hasPin: boolean;
  onUpdateSettings: (patch: Partial<AppSettings>) => void;
  onSetPin: (pin: string) => Promise<boolean>;
  onRemovePin: () => void;
  onLockNow: () => void;
  onExportJSON: () => string;
  onImportJSON: (json: string) => { ok: boolean; count: number; error?: string };
  onOpenCalendarSync: () => void;
  onLoadSampleData: () => void;
  onClearAll: () => void;
  onToast: (message: string) => void;
}

export const SettingsView: React.FC<SettingsViewProps> = ({
  settings,
  documentsCount,
  hasPin,
  onUpdateSettings,
  onSetPin,
  onRemovePin,
  onLockNow,
  onExportJSON,
  onImportJSON,
  onOpenCalendarSync,
  onLoadSampleData,
  onClearAll,
  onToast,
}) => {
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const [pinInput, setPinInput] = useState('');
  const [pinConfirm, setPinConfirm] = useState('');
  const [pinError, setPinError] = useState('');
  const [confirmClear, setConfirmClear] = useState(false);

  const handleSavePin = async (e: React.FormEvent) => {
    e.preventDefault();
    setPinError('');
    if (!/^\d{4,6}$/.test(pinInput)) {
      setPinError('يجب أن يتكون رمز القفل من 4 إلى 6 أرقام فقط.');
      return;
    }
    if (pinInput !== pinConfirm) {
      setPinError('رمزا القفل غير متطابقين.');
      return;
    }
    const ok = await onSetPin(pinInput);
    if (ok) {
      setPinInput('');
      setPinConfirm('');
      onToast('تم تفعيل قفل الخصوصية بنجاح.');
    }
  };

  const handleExportBackup = () => {
    const json = onExportJSON();
    const dateStamp = new Date().toISOString().slice(0, 10);
    downloadTextFile(
      `wathaiqi-backup-${dateStamp}.json`,
      json,
      'application/json;charset=utf-8'
    );
    onToast('تم تنزيل ملف النسخة الاحتياطية (JSON).');
  };

  const handleImportFile = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const text = await file.text();
      const res = onImportJSON(text);
      if (res.ok) {
        onToast(`تم استعادة ${res.count} وثيقة بنجاح.`);
      } else {
        onToast(res.error || 'تعذر استيراد النسخة الاحتياطية.');
      }
    } catch {
      onToast('تعذر قراءة الملف المختار.');
    } finally {
      e.target.value = '';
    }
  };

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight text-[var(--text-primary)]">
          الخصوصية والنسخ الاحتياطي
        </h1>
        <p className="mt-1 text-sm text-[var(--text-secondary)]">
          تحفظ جميع بياناتك محليًا داخل متصفحك فقط بدون رفع تلقائي. تحكم بالإعدادات والأمان والنسخ هنا.
        </p>
      </div>

      {/* PWA Install Card */}
      <PWAInstallButton variant="card" onToast={onToast} />

      <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
        {/* General Preferences */}
        <section className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-5">
          <h2 className="text-sm font-bold text-[var(--text-primary)]">
            إعدادات التذكير والعرض
          </h2>
          <p className="mt-0.5 text-xs text-[var(--text-muted)]">
            تخصيص العملة، التاريخ الهجري، ومهلة التنبيهات الافتراضية.
          </p>

          <div className="mt-5 space-y-4">
            <div>
              <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                العملة الأساسية
              </label>
              <select
                value={settings.currency}
                onChange={(e) =>
                  onUpdateSettings({ currency: e.target.value as CurrencyCode })
                }
                className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-sm text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
              >
                {(Object.keys(CURRENCIES) as CurrencyCode[]).map((code) => (
                  <option key={code} value={code}>
                    {CURRENCIES[code].label}
                  </option>
                ))}
              </select>
            </div>

            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                  التذكير الافتراضي (بالأيام)
                </label>
                <input
                  type="number"
                  min={1}
                  max={365}
                  value={settings.defaultReminderDays}
                  onChange={(e) =>
                    onUpdateSettings({
                      defaultReminderDays: Math.max(1, Number(e.target.value) || 30),
                    })
                  }
                  className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 tabular-nums text-sm text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
                />
              </div>

              <div>
                <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                  عتبة الحالة العاجلة (بالأيام)
                </label>
                <input
                  type="number"
                  min={1}
                  max={180}
                  value={settings.urgentThresholdDays}
                  onChange={(e) =>
                    onUpdateSettings({
                      urgentThresholdDays: Math.max(1, Number(e.target.value) || 14),
                    })
                  }
                  className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 tabular-nums text-sm text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
                />
              </div>
            </div>

            <label className="flex cursor-pointer items-center justify-between rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3.5 py-3">
              <div>
                <div className="text-xs font-semibold text-[var(--text-primary)]">
                  إظهار التاريخ الهجري (أم القرى)
                </div>
                <div className="text-[11px] text-[var(--text-muted)]">
                  يعرض التاريخ الهجري بجانب الميلادي في الجداول والتقويم والتذكيرات
                </div>
              </div>
              <input
                type="checkbox"
                checked={settings.showHijriDates}
                onChange={(e) =>
                  onUpdateSettings({ showHijriDates: e.target.checked })
                }
                className="h-4 w-4 accent-[var(--accent-primary)]"
              />
            </label>
          </div>
        </section>

        {/* Privacy PIN Lock */}
        <section className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-5">
          <div className="flex items-center justify-between">
            <div>
              <h2 className="text-sm font-bold text-[var(--text-primary)]">
                قفل الخصوصية برمز PIN
              </h2>
              <p className="mt-0.5 text-xs text-[var(--text-muted)]">
                حماية محلية مشفرة (SHA-256) تقفل السجل تلقائيًا عند إعادة فتح الصفحة.
              </p>
            </div>
            <ShieldCheck
              className={`h-5 w-5 ${
                hasPin ? 'text-[var(--status-safe)]' : 'text-[var(--text-muted)]'
              }`}
            />
          </div>

          {hasPin ? (
            <div className="mt-5 space-y-4">
              <div className="rounded-lg border border-[var(--border-subtle)] bg-[var(--status-safe-soft)] p-3.5 text-xs text-[var(--text-primary)]">
                قفل الخصوصية مفعّل حاليًا لحماية بيانات وثائقك على هذا الجهاز.
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <button
                  type="button"
                  onClick={onLockNow}
                  className="inline-flex items-center gap-1.5 rounded-lg bg-[var(--accent-primary)] px-3.5 py-2 text-xs font-semibold text-white hover:bg-[var(--accent-primary-hover)]"
                >
                  <Lock className="h-3.5 w-3.5" />
                  قفل التطبيق الآن
                </button>
                <button
                  type="button"
                  onClick={() => {
                    onRemovePin();
                    onToast('تم إلغاء رمز القفل.');
                  }}
                  className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] px-3.5 py-2 text-xs font-semibold text-[var(--status-danger)] hover:bg-[var(--status-danger-soft)]"
                >
                  <Unlock className="h-3.5 w-3.5" />
                  إزالة القفل
                </button>
              </div>
            </div>
          ) : (
            <form onSubmit={handleSavePin} className="mt-5 space-y-3">
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div>
                  <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                    رمز جديد (4-6 أرقام)
                  </label>
                  <input
                    type="password"
                    inputMode="numeric"
                    maxLength={6}
                    value={pinInput}
                    onChange={(e) => setPinInput(e.target.value.replace(/\D/g, ''))}
                    placeholder="••••"
                    className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-center font-mono tracking-widest text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
                  />
                </div>
                <div>
                  <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                    تأكيد الرمز
                  </label>
                  <input
                    type="password"
                    inputMode="numeric"
                    maxLength={6}
                    value={pinConfirm}
                    onChange={(e) => setPinConfirm(e.target.value.replace(/\D/g, ''))}
                    placeholder="••••"
                    className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-center font-mono tracking-widest text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
                  />
                </div>
              </div>
              {pinError && (
                <p className="text-xs font-medium text-[var(--status-danger)]">
                  {pinError}
                </p>
              )}
              <button
                type="submit"
                className="inline-flex items-center gap-1.5 rounded-lg bg-[var(--accent-primary)] px-4 py-2 text-xs font-semibold text-white hover:bg-[var(--accent-primary-hover)]"
              >
                <Lock className="h-3.5 w-3.5" />
                تفعيل القفل المحلي
              </button>
            </form>
          )}
        </section>

        {/* Backup & Calendar Export */}
        <section className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-5">
          <h2 className="text-sm font-bold text-[var(--text-primary)]">
            النسخ الاحتياطي والمزامنة
          </h2>
          <p className="mt-0.5 text-xs text-[var(--text-muted)]">
            احتفظ بنسخة احتياطية كاملة بصيغة JSON أو صدّر التنبيهات لتقويم الجوال.
          </p>

          <div className="mt-4 flex flex-wrap items-center gap-2.5">
            <button
              type="button"
              onClick={handleExportBackup}
              className="inline-flex items-center gap-1.5 rounded-lg bg-[var(--accent-primary)] px-3.5 py-2 text-xs font-semibold text-white hover:bg-[var(--accent-primary-hover)]"
            >
              <Download className="h-3.5 w-3.5" />
              تصدير نسخة احتياطية (JSON)
            </button>

            <button
              type="button"
              onClick={() => fileInputRef.current?.click()}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3.5 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)]"
            >
              <Upload className="h-3.5 w-3.5" />
              استيراد نسخة احتياطية
            </button>
            <input
              ref={fileInputRef}
              type="file"
              accept="application/json,.json"
              onChange={handleImportFile}
              className="hidden"
            />

            <button
              type="button"
              onClick={onOpenCalendarSync}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3.5 py-2 text-xs font-semibold text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
            >
              <CalendarPlus className="h-3.5 w-3.5" />
              تصدير تذكيرات (.ics)
            </button>
          </div>
        </section>

        {/* Local Data Management */}
        <section className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-5">
          <div className="flex items-center justify-between">
            <div>
              <h2 className="text-sm font-bold text-[var(--text-primary)]">
                إدارة السجل المحلي
              </h2>
              <p className="mt-0.5 text-xs text-[var(--text-muted)] tabular-nums">
                عدد الوثائق المحفوظة حاليًا: {documentsCount}
              </p>
            </div>
            <Database className="h-4 w-4 text-[var(--text-muted)]" />
          </div>

          <div className="mt-4 flex flex-wrap items-center gap-2.5">
            <button
              type="button"
              onClick={() => {
                onLoadSampleData();
                onToast('تم تحميل البيانات التجريبية.');
              }}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3.5 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)]"
            >
              تحميل بيانات تجريبية
            </button>

            {!confirmClear ? (
              <button
                type="button"
                onClick={() => setConfirmClear(true)}
                className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] px-3.5 py-2 text-xs font-semibold text-[var(--status-danger)] hover:bg-[var(--status-danger-soft)]"
              >
                <Trash2 className="h-3.5 w-3.5" />
                مسح جميع الوثائق
              </button>
            ) : (
              <div className="flex items-center gap-2 rounded-lg border border-[var(--status-danger)]/40 bg-[var(--status-danger-soft)] px-3 py-1.5 text-xs">
                <span className="font-semibold text-[var(--status-danger)]">
                  تأكيد المسح النهائي؟
                </span>
                <button
                  type="button"
                  onClick={() => {
                    onClearAll();
                    setConfirmClear(false);
                    onToast('تم تفريغ جميع الوثائق.');
                  }}
                  className="font-bold text-[var(--status-danger)] underline"
                >
                  نعم، امسح
                </button>
                <button
                  type="button"
                  onClick={() => setConfirmClear(false)}
                  className="text-[var(--text-secondary)]"
                >
                  إلغاء
                </button>
              </div>
            )}
          </div>
        </section>
      </div>
    </div>
  );
};
