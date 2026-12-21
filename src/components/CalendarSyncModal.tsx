import React, { useMemo, useState } from 'react';
import { CalendarPlus, Download, ExternalLink, X } from 'lucide-react';
import type { AppSettings, ComputedDocument } from '../types/document';
import {
  buildGoogleCalendarEventUrl,
  downloadTextFile,
  formatGregorianDate,
  generateICSContent,
} from '../utils/dates';

interface CalendarSyncModalProps {
  documents: ComputedDocument[];
  holders: string[];
  settings: AppSettings;
  onClose: () => void;
  onToast: (message: string) => void;
}

export const CalendarSyncModal: React.FC<CalendarSyncModalProps> = ({
  documents,
  holders,
  settings,
  onClose,
  onToast,
}) => {
  const [scope, setScope] = useState<'all' | 'upcoming' | 'holder'>('all');
  const [selectedHolder, setSelectedHolder] = useState(holders[0] ?? '');
  const [includeSameDay, setIncludeSameDay] = useState(true);
  const [includeExtra7, setIncludeExtra7] = useState(true);
  const [includeExtra1, setIncludeExtra1] = useState(true);
  const [includeHijri, setIncludeHijri] = useState(settings.showHijriDates);

  const targetDocs = useMemo(() => {
    if (scope === 'upcoming') {
      return documents.filter((d) => d.daysRemaining <= 90);
    }
    if (scope === 'holder' && selectedHolder) {
      return documents.filter((d) => d.holder === selectedHolder);
    }
    return documents;
  }, [documents, scope, selectedHolder]);

  const handleDownload = () => {
    if (targetDocs.length === 0) {
      onToast('لا توجد بنود مطابقة للنطاق المختار.');
      return;
    }
    const extraDays: number[] = [];
    if (includeExtra7) extraDays.push(7);
    if (includeExtra1) extraDays.push(1);

    const ics = generateICSContent(targetDocs, settings.currency, {
      includeSameDayAlarm: includeSameDay,
      extraReminderDays: extraDays,
      includeHijriInDescription: includeHijri,
      calendarName: 'تذكيرات وثائقي',
    });

    downloadTextFile(
      `wathaiqi-reminders-${new Date().toISOString().slice(0, 10)}.ics`,
      ics,
      'text/calendar;charset=utf-8'
    );
    onToast(`تم تصدير ${targetDocs.length} موعد مع التنبيهات إلى ملف تقويم (.ics).`);
    onClose();
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 backdrop-blur-xs">
      <div className="flex max-h-[90vh] w-full max-w-md flex-col rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] shadow-xl">
        <div className="flex items-center justify-between border-b border-[var(--border-subtle)] px-5 py-4">
          <div className="flex items-center gap-2">
            <CalendarPlus className="h-4 w-4 text-[var(--accent-primary)]" />
            <h2 className="text-sm font-bold text-[var(--text-primary)]">
              مزامنة وتفعيل التذكير في التقويم
            </h2>
          </div>
          <button
            type="button"
            onClick={onClose}
            className="inline-flex h-7 w-7 items-center justify-center rounded-lg text-[var(--text-muted)] hover:bg-[var(--bg-subtle)]"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div className="space-y-4 overflow-y-auto p-5 text-xs">
          <p className="leading-relaxed text-[var(--text-secondary)]">
            افتح أي موعد مباشرة في <strong>تقويم Google</strong> لحفظه وتفعيل المنبّه، أو نزّل ملف <strong>.ics</strong> لاستيراد كل المواعيد دفعة واحدة على تقويم الجوال.
          </p>

          {/* Direct Google Calendar Links */}
          {targetDocs.length > 0 && (
            <div className="space-y-1.5 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-subtle)] p-3">
              <div className="font-bold text-[var(--text-primary)]">
                فتح مباشرة في تقويم Google (بضغطة واحدة):
              </div>
              <div className="max-h-36 space-y-1.5 overflow-y-auto">
                {targetDocs.slice(0, 8).map((doc) => (
                  <div
                    key={doc.id}
                    className="flex items-center justify-between gap-2 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-2.5 py-2"
                  >
                    <div className="min-w-0">
                      <div className="truncate font-semibold text-[var(--text-primary)]">
                        {doc.title}
                      </div>
                      <div className="tabular-nums text-[11px] text-[var(--text-muted)]">
                        {formatGregorianDate(doc.expiryDate)} · {doc.holder}
                      </div>
                    </div>
                    <a
                      href={buildGoogleCalendarEventUrl(
                        doc,
                        settings.currency,
                        includeHijri
                      )}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="inline-flex shrink-0 items-center gap-1 rounded-md bg-[var(--accent-primary-soft)] px-2.5 py-1.5 text-[11px] font-bold text-[var(--accent-primary)] hover:opacity-90"
                    >
                      <ExternalLink className="h-3 w-3" />
                      فتح بالتقويم
                    </a>
                  </div>
                ))}
              </div>
            </div>
          )}

          {/* Scope */}
          <div className="space-y-2">
            <span className="font-bold text-[var(--text-primary)]">نطاق تصدير الكل (.ics)</span>
            <div className="grid grid-cols-3 gap-1.5">
              {[
                { id: 'all' as const, label: 'الكل' },
                { id: 'upcoming' as const, label: 'القادمة (90 يوم)' },
                { id: 'holder' as const, label: 'حسب المالك' },
              ].map((opt) => (
                <button
                  key={opt.id}
                  type="button"
                  onClick={() => setScope(opt.id)}
                  className={`rounded-lg border px-2.5 py-2 font-semibold transition-colors ${
                    scope === opt.id
                      ? 'border-[var(--accent-primary)] bg-[var(--accent-primary-soft)] text-[var(--accent-primary)]'
                      : 'border-[var(--border-subtle)] bg-[var(--bg-subtle)] text-[var(--text-secondary)]'
                  }`}
                >
                  {opt.label}
                </button>
              ))}
            </div>

            {scope === 'holder' && holders.length > 0 && (
              <select
                value={selectedHolder}
                onChange={(e) => setSelectedHolder(e.target.value)}
                className="w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-xs text-[var(--text-primary)]"
              >
                {holders.map((h) => (
                  <option key={h} value={h}>
                    {h}
                  </option>
                ))}
              </select>
            )}
          </div>

          {/* Alarm Options */}
          <div className="space-y-2 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-subtle)] p-3.5">
            <span className="font-bold text-[var(--text-primary)]">
              التنبيهات المدمجة مع كل موعد
            </span>
            <label className="flex cursor-pointer items-center gap-2 text-[var(--text-secondary)]">
              <input
                type="checkbox"
                checked={includeExtra7}
                onChange={(e) => setIncludeExtra7(e.target.checked)}
                className="h-4 w-4 accent-[var(--accent-primary)]"
              />
              تنبيه إضافي قبل 7 أيام من الموعد
            </label>
            <label className="flex cursor-pointer items-center gap-2 text-[var(--text-secondary)]">
              <input
                type="checkbox"
                checked={includeExtra1}
                onChange={(e) => setIncludeExtra1(e.target.checked)}
                className="h-4 w-4 accent-[var(--accent-primary)]"
              />
              تنبيه إضافي قبل يوم واحد من الموعد
            </label>
            <label className="flex cursor-pointer items-center gap-2 text-[var(--text-secondary)]">
              <input
                type="checkbox"
                checked={includeSameDay}
                onChange={(e) => setIncludeSameDay(e.target.checked)}
                className="h-4 w-4 accent-[var(--accent-primary)]"
              />
              تنبيه في وقت الموعد المحدد
            </label>
            <label className="flex cursor-pointer items-center gap-2 text-[var(--text-secondary)]">
              <input
                type="checkbox"
                checked={includeHijri}
                onChange={(e) => setIncludeHijri(e.target.checked)}
                className="h-4 w-4 accent-[var(--accent-primary)]"
              />
              تضمين التاريخ الهجري داخل وصف الموعد
            </label>
          </div>

          <div className="flex items-center justify-between border-t border-[var(--border-subtle)] pt-4">
            <span className="tabular-nums font-semibold text-[var(--text-muted)]">
              سيتم تصدير {targetDocs.length} موعد
            </span>
            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={onClose}
                className="rounded-lg border border-[var(--border-subtle)] px-3.5 py-2 font-semibold text-[var(--text-secondary)]"
              >
                إلغاء
              </button>
              <button
                type="button"
                onClick={handleDownload}
                className="inline-flex items-center gap-1.5 rounded-lg bg-[var(--accent-primary)] px-4 py-2 font-semibold text-white hover:bg-[var(--accent-primary-hover)]"
              >
                <Download className="h-3.5 w-3.5" />
                تنزيل الكل (.ics)
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
};
