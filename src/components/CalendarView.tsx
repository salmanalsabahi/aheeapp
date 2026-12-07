import React, { useMemo, useState } from 'react';
import {
  CalendarPlus,
  ChevronLeft,
  ChevronRight,
  RotateCcw,
} from 'lucide-react';
import { CATEGORY_LABELS } from '../data/presets';
import type {
  AppSettings,
  ComputedDocument,
  DocumentStatus,
} from '../types/document';
import {
  buildCalendarMonthGrid,
  formatCurrency,
  formatDaysRemainingLabel,
  formatGregorianDate,
  formatHijriDate,
  formatHijriMonthSpan,
  GREGORIAN_WEEKDAYS,
} from '../utils/dates';

interface CalendarViewProps {
  documents: ComputedDocument[];
  settings: AppSettings;
  onOpenDetail: (doc: ComputedDocument) => void;
  onOpenCalendarSync: () => void;
}

const STATUS_DOT: Record<DocumentStatus, string> = {
  expired: 'bg-[var(--status-danger)]',
  urgent: 'bg-[var(--status-danger)]',
  warning: 'bg-[var(--status-warning)]',
  safe: 'bg-[var(--status-safe)]',
};

export const CalendarView: React.FC<CalendarViewProps> = ({
  documents,
  settings,
  onOpenDetail,
  onOpenCalendarSync,
}) => {
  const now = new Date();
  const [viewYear, setViewYear] = useState(now.getFullYear());
  const [viewMonth, setViewMonth] = useState(now.getMonth());
  const [selectedISO, setSelectedISO] = useState<string | null>(null);

  const cells = useMemo(
    () => buildCalendarMonthGrid(viewYear, viewMonth, documents),
    [viewYear, viewMonth, documents]
  );

  const monthLabel = useMemo(() => {
    const d = new Date(viewYear, viewMonth, 1, 12, 0, 0, 0);
    return new Intl.DateTimeFormat('ar-SA-u-nu-latn', {
      month: 'long',
      year: 'numeric',
    }).format(d);
  }, [viewYear, viewMonth]);

  const hijriSpan = useMemo(
    () => formatHijriMonthSpan(viewYear, viewMonth),
    [viewYear, viewMonth]
  );

  const monthDocuments = useMemo(() => {
    const prefix = `${viewYear}-${String(viewMonth + 1).padStart(2, '0')}`;
    return documents
      .filter((d) => d.expiryDate.startsWith(prefix))
      .sort((a, b) => a.expiryDate.localeCompare(b.expiryDate));
  }, [documents, viewYear, viewMonth]);

  const displayedSideDocs = useMemo(() => {
    if (selectedISO) {
      return documents.filter((d) => d.expiryDate === selectedISO);
    }
    return monthDocuments;
  }, [selectedISO, documents, monthDocuments]);

  const goPrevMonth = () => {
    setSelectedISO(null);
    if (viewMonth === 0) {
      setViewYear((y) => y - 1);
      setViewMonth(11);
    } else {
      setViewMonth((m) => m - 1);
    }
  };

  const goNextMonth = () => {
    setSelectedISO(null);
    if (viewMonth === 11) {
      setViewYear((y) => y + 1);
      setViewMonth(0);
    } else {
      setViewMonth((m) => m + 1);
    }
  };

  const goToday = () => {
    const today = new Date();
    setViewYear(today.getFullYear());
    setViewMonth(today.getMonth());
    setSelectedISO(null);
  };

  return (
    <div className="space-y-5">
      {/* Header */}
      <div className="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[var(--text-primary)]">
            التقويم الشهري
          </h1>
          <p className="mt-1 text-sm text-[var(--text-secondary)]">
            عرض مزدوج ميلادي وهجري (أم القرى) لجميع مواعيد التجديد والاستحقاقات.
          </p>
        </div>
        <button
          type="button"
          onClick={onOpenCalendarSync}
          className="inline-flex items-center justify-center gap-1.5 rounded-lg bg-[var(--accent-primary)] px-3.5 py-2 text-xs font-semibold text-white hover:bg-[var(--accent-primary-hover)]"
        >
          <CalendarPlus className="h-4 w-4" />
          مزامنة التذكيرات للجوال (.ics)
        </button>
      </div>

      <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
        {/* Calendar Grid */}
        <section className="overflow-hidden rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] lg:col-span-8">
          {/* Month Nav */}
          <div className="flex flex-wrap items-center justify-between gap-3 border-b border-[var(--border-subtle)] px-5 py-3.5">
            <div>
              <h2 className="text-base font-bold text-[var(--text-primary)]">
                {monthLabel}
              </h2>
              {settings.showHijriDates && (
                <p className="text-xs font-medium text-[var(--accent-primary)]">
                  {hijriSpan}
                </p>
              )}
            </div>

            <div className="flex items-center gap-1.5">
              <button
                type="button"
                onClick={goPrevMonth}
                title="الشهر السابق"
                className="inline-flex h-8 w-8 items-center justify-center rounded-lg border border-[var(--border-subtle)] text-[var(--text-secondary)] hover:border-[var(--border-strong)] hover:text-[var(--text-primary)]"
              >
                <ChevronRight className="h-4 w-4" />
              </button>
              <button
                type="button"
                onClick={goToday}
                className="inline-flex items-center gap-1 rounded-lg border border-[var(--border-subtle)] px-2.5 py-1.5 text-xs font-medium text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
              >
                <RotateCcw className="h-3 w-3" />
                اليوم
              </button>
              <button
                type="button"
                onClick={goNextMonth}
                title="الشهر التالي"
                className="inline-flex h-8 w-8 items-center justify-center rounded-lg border border-[var(--border-subtle)] text-[var(--text-secondary)] hover:border-[var(--border-strong)] hover:text-[var(--text-primary)]"
              >
                <ChevronLeft className="h-4 w-4" />
              </button>
            </div>
          </div>

          {/* Weekday Headers */}
          <div className="grid grid-cols-7 border-b border-[var(--border-subtle)] bg-[var(--bg-subtle)] text-center text-[11px] font-semibold text-[var(--text-muted)]">
            {GREGORIAN_WEEKDAYS.map((day) => (
              <div key={day} className="py-2">
                {day}
              </div>
            ))}
          </div>

          {/* Day Cells */}
          <div className="grid grid-cols-7 divide-x divide-x-reverse divide-y divide-[var(--border-subtle)]">
            {cells.map((cell) => {
              const isSelected = selectedISO === cell.iso;
              return (
                <button
                  key={cell.iso}
                  type="button"
                  onClick={() =>
                    setSelectedISO((prev) => (prev === cell.iso ? null : cell.iso))
                  }
                  className={`flex min-h-[78px] flex-col justify-between p-2 text-right transition-colors sm:min-h-[90px] ${
                    !cell.inCurrentMonth
                      ? 'bg-[var(--bg-subtle)]/50 text-[var(--text-muted)]'
                      : 'bg-[var(--bg-surface)] text-[var(--text-primary)]'
                  } ${
                    isSelected
                      ? 'ring-2 ring-inset ring-[var(--accent-primary)]'
                      : 'hover:bg-[var(--bg-surface-hover)]'
                  }`}
                >
                  <div className="flex w-full items-start justify-between gap-1">
                    <span
                      className={`inline-flex h-6 w-6 items-center justify-center rounded-md tabular-nums text-xs font-bold ${
                        cell.isToday
                          ? 'bg-[var(--accent-primary)] text-white'
                          : ''
                      }`}
                    >
                      {cell.dayNumber}
                    </span>
                    {settings.showHijriDates && (
                      <span className="tabular-nums text-[10px] text-[var(--text-muted)]">
                        {cell.hijriDay === 1
                          ? `${cell.hijriDay} ${cell.hijriMonthName}`
                          : cell.hijriDay}
                      </span>
                    )}
                  </div>

                  {cell.documents.length > 0 && (
                    <div className="mt-1.5 space-y-1">
                      {cell.documents.slice(0, 2).map((d) => (
                        <div
                          key={d.id}
                          className="flex items-center gap-1 truncate text-[10px] font-medium text-[var(--text-secondary)]"
                        >
                          <span
                            className={`h-1.5 w-1.5 shrink-0 rounded-full ${STATUS_DOT[d.status]}`}
                          />
                          <span className="truncate">{d.title}</span>
                        </div>
                      ))}
                      {cell.documents.length > 2 && (
                        <div className="tabular-nums text-[10px] font-semibold text-[var(--accent-primary)]">
                          +{cell.documents.length - 2} أخرى
                        </div>
                      )}
                    </div>
                  )}
                </button>
              );
            })}
          </div>
        </section>

        {/* Side List */}
        <section className="flex flex-col rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] lg:col-span-4">
          <div className="flex items-center justify-between border-b border-[var(--border-subtle)] px-5 py-3.5">
            <div>
              <h2 className="text-sm font-bold text-[var(--text-primary)]">
                {selectedISO
                  ? `استحقاقات ${formatGregorianDate(selectedISO)}`
                  : `استحقاقات ${monthLabel}`}
              </h2>
              {selectedISO && settings.showHijriDates && (
                <p className="text-xs text-[var(--text-muted)]">
                  {formatHijriDate(selectedISO)}
                </p>
              )}
            </div>
            {selectedISO && (
              <button
                type="button"
                onClick={() => setSelectedISO(null)}
                className="text-xs font-semibold text-[var(--accent-primary)] hover:underline"
              >
                عرض الشهر كاملًا
              </button>
            )}
          </div>

          {displayedSideDocs.length === 0 ? (
            <div className="flex flex-1 flex-col items-center justify-center p-8 text-center">
              <p className="text-sm font-semibold text-[var(--text-primary)]">
                لا توجد استحقاقات في هذا النطاق
              </p>
              <p className="mt-1 text-xs text-[var(--text-muted)]">
                اختر يومًا آخر أو انتقل للأشهر القادمة لمراجعة المواعيد المجدولة.
              </p>
            </div>
          ) : (
            <div className="divide-y divide-[var(--border-subtle)]">
              {displayedSideDocs.map((doc) => (
                <button
                  key={doc.id}
                  type="button"
                  onClick={() => onOpenDetail(doc)}
                  className="block w-full px-5 py-3.5 text-right transition-colors hover:bg-[var(--bg-surface-hover)]"
                >
                  <div className="flex items-center justify-between gap-2">
                    <div className="flex items-center gap-2 truncate">
                      <span
                        className={`h-2 w-2 shrink-0 rounded-full ${STATUS_DOT[doc.status]}`}
                      />
                      <span className="truncate text-sm font-semibold text-[var(--text-primary)]">
                        {doc.title}
                      </span>
                    </div>
                    <span className="shrink-0 tabular-nums text-xs font-semibold text-[var(--text-primary)]">
                      {doc.estimatedCost > 0
                        ? formatCurrency(doc.estimatedCost, settings.currency)
                        : 'مجاني'}
                    </span>
                  </div>
                  <div className="mt-1 flex flex-wrap items-center gap-x-2 text-xs text-[var(--text-muted)]">
                    <span>{doc.holder}</span>
                    <span>·</span>
                    <span>{CATEGORY_LABELS[doc.category]}</span>
                    <span>·</span>
                    <span className="tabular-nums">
                      {formatDaysRemainingLabel(doc.daysRemaining)}
                    </span>
                  </div>
                  <div className="mt-1 tabular-nums text-[11px] text-[var(--text-muted)]">
                    {formatGregorianDate(doc.expiryDate)}
                    {settings.showHijriDates
                      ? ` · ${formatHijriDate(doc.expiryDate)}`
                      : ''}
                  </div>
                </button>
              ))}
            </div>
          )}
        </section>
      </div>
    </div>
  );
};
