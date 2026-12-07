import React, { useState } from 'react';
import { RefreshCw, X } from 'lucide-react';
import { RECURRENCE_LABELS } from '../data/presets';
import type { AppSettings, ComputedDocument } from '../types/document';
import {
  addRecurrenceToDate,
  formatGregorianDate,
  formatHijriDate,
  getTodayISO,
} from '../utils/dates';

interface RenewModalProps {
  doc: ComputedDocument;
  settings: AppSettings;
  onClose: () => void;
  onConfirm: (
    id: string,
    newExpiry: string,
    actualCost: number,
    note?: string,
    resetChecklist?: boolean
  ) => void;
}

export const RenewModal: React.FC<RenewModalProps> = ({
  doc,
  settings,
  onClose,
  onConfirm,
}) => {
  const baseDate = doc.daysRemaining < 0 ? getTodayISO() : doc.expiryDate;
  const suggestedDate = addRecurrenceToDate(baseDate, doc.recurrence);

  const [newExpiry, setNewExpiry] = useState(suggestedDate);
  const [actualCost, setActualCost] = useState(doc.estimatedCost);
  const [note, setNote] = useState('');
  const [resetChecklist, setResetChecklist] = useState(true);

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!newExpiry) return;
    onConfirm(doc.id, newExpiry, Math.max(0, Number(actualCost) || 0), note, resetChecklist);
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 backdrop-blur-xs">
      <div className="w-full max-w-md rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] shadow-xl">
        <div className="flex items-center justify-between border-b border-[var(--border-subtle)] px-5 py-4">
          <div className="flex items-center gap-2">
            <RefreshCw className="h-4 w-4 text-[var(--accent-primary)]" />
            <h2 className="text-sm font-bold text-[var(--text-primary)]">
              تسجيل تجديد الوثيقة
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

        <form onSubmit={handleSubmit} className="space-y-4 p-5">
          <div className="rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] p-3 text-xs">
            <div className="font-bold text-[var(--text-primary)]">{doc.title}</div>
            <div className="mt-1 tabular-nums text-[var(--text-muted)]">
              تاريخ الانتهاء السابق: {formatGregorianDate(doc.expiryDate)} · الدورة:{' '}
              {RECURRENCE_LABELS[doc.recurrence]}
            </div>
          </div>

          <div>
            <label className="block text-xs font-semibold text-[var(--text-secondary)]">
              تاريخ الانتهاء الجديد *
            </label>
            <input
              type="date"
              required
              value={newExpiry}
              onChange={(e) => setNewExpiry(e.target.value)}
              className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 tabular-nums text-sm text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
            />
            {settings.showHijriDates && newExpiry && (
              <p className="mt-1 tabular-nums text-[11px] text-[var(--text-muted)]">
                الموافق هجريًا: {formatHijriDate(newExpiry)}
              </p>
            )}
          </div>

          <div>
            <label className="block text-xs font-semibold text-[var(--text-secondary)]">
              التكلفة الفعلية للتجديد ({settings.currency})
            </label>
            <input
              type="number"
              min={0}
              value={actualCost}
              onChange={(e) => setActualCost(Number(e.target.value) || 0)}
              className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 tabular-nums text-sm text-[var(--text-primary)]"
            />
          </div>

          <div>
            <label className="block text-xs font-semibold text-[var(--text-secondary)]">
              ملاحظة على التجديد (اختياري)
            </label>
            <input
              type="text"
              value={note}
              onChange={(e) => setNote(e.target.value)}
              placeholder="مثال: تم السداد عبر سداد، رقم الإيصال..."
              className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-sm text-[var(--text-primary)]"
            />
          </div>

          {doc.checklist.length > 0 && (
            <label className="flex cursor-pointer items-center gap-2 text-xs text-[var(--text-secondary)]">
              <input
                type="checkbox"
                checked={resetChecklist}
                onChange={(e) => setResetChecklist(e.target.checked)}
                className="h-4 w-4 accent-[var(--accent-primary)]"
              />
              إعادة تعيين قائمة خطوات التجديد للدورة القادمة
            </label>
          )}

          <div className="flex items-center justify-end gap-2 border-t border-[var(--border-subtle)] pt-4">
            <button
              type="button"
              onClick={onClose}
              className="rounded-lg border border-[var(--border-subtle)] px-4 py-2 text-xs font-semibold text-[var(--text-secondary)]"
            >
              إلغاء
            </button>
            <button
              type="submit"
              className="rounded-lg bg-[var(--accent-primary)] px-4 py-2 text-xs font-semibold text-white hover:bg-[var(--accent-primary-hover)]"
            >
              تأكيد التجديد
            </button>
          </div>
        </form>
      </div>
    </div>
  );
};
