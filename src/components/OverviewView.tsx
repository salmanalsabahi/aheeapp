import React, { useMemo } from 'react';
import {
  AlertTriangle,
  ArrowUpLeft,
  CalendarPlus,
  CheckCircle2,
  Copy,
  ExternalLink,
  Plane,
  Plus,
  RefreshCw,
} from 'lucide-react';
import { CATEGORY_LABELS } from '../data/presets';
import type {
  AppSettings,
  AppView,
  ComputedDocument,
  DocumentStatus,
} from '../types/document';
import {
  build12MonthForecast,
  buildPlainTextSummary,
  formatCurrency,
  formatDaysRemainingLabel,
  formatGregorianDate,
  formatHijriDate,
  isPassportDocument,
} from '../utils/dates';
import { sanitizeExternalUrl } from '../utils/security';

interface OverviewViewProps {
  documents: ComputedDocument[];
  settings: AppSettings;
  onAddNew: () => void;
  onOpenDetail: (doc: ComputedDocument) => void;
  onQuickRenew: (doc: ComputedDocument) => void;
  onOpenCalendarSync: () => void;
  onNavigate: (view: AppView) => void;
  onToast: (message: string) => void;
}

const STATUS_DOT: Record<DocumentStatus, string> = {
  expired: 'bg-[var(--status-danger)]',
  urgent: 'bg-[var(--status-danger)]',
  warning: 'bg-[var(--status-warning)]',
  safe: 'bg-[var(--status-safe)]',
};

const STATUS_TEXT: Record<DocumentStatus, string> = {
  expired: 'text-[var(--status-danger)]',
  urgent: 'text-[var(--status-danger)]',
  warning: 'text-[var(--status-warning)]',
  safe: 'text-[var(--status-safe)]',
};

const STATUS_LABEL: Record<DocumentStatus, string> = {
  expired: 'منتهية',
  urgent: 'عاجل',
  warning: 'قريبة',
  safe: 'سارية',
};

export const OverviewView: React.FC<OverviewViewProps> = ({
  documents,
  settings,
  onAddNew,
  onOpenDetail,
  onQuickRenew,
  onOpenCalendarSync,
  onNavigate,
  onToast,
}) => {
  const stats = useMemo(() => {
    const urgentOrExpired = documents.filter(
      (d) => d.status === 'expired' || d.status === 'urgent'
    );
    const due30 = documents.filter((d) => d.daysRemaining <= 30);
    const avoidablePenalties = documents
      .filter((d) => d.status === 'expired' || d.status === 'urgent' || d.status === 'warning')
      .reduce((sum, d) => sum + (d.latePenalty || 0), 0);

    const forecast12 = build12MonthForecast(documents, 12);
    const yearlyTotal = forecast12.reduce((sum, b) => sum + b.totalCost, 0);
    const monthlyReserve = Math.ceil(yearlyTotal / 12);

    const passportAlerts = documents.filter(
      (d) => isPassportDocument(d) && d.daysRemaining <= 180
    );

    return {
      urgentOrExpired,
      due30Count: due30.length,
      due30Cost: due30.reduce((sum, d) => sum + (d.estimatedCost || 0), 0),
      avoidablePenalties,
      monthlyReserve,
      yearlyTotal,
      forecast6: forecast12.slice(0, 6),
      passportAlerts,
    };
  }, [documents]);

  const urgentQueue = useMemo(() => {
    return documents
      .filter(
        (d) =>
          d.status === 'expired' ||
          d.status === 'urgent' ||
          d.status === 'warning'
      )
      .slice(0, 6);
  }, [documents]);

  const maxForecast6 = useMemo(() => {
    return Math.max(...stats.forecast6.map((m) => m.totalCost), 1);
  }, [stats.forecast6]);

  const handleCopySummary = async () => {
    const text = buildPlainTextSummary(
      documents,
      settings.currency,
      settings.showHijriDates
    );
    try {
      await navigator.clipboard.writeText(text);
      onToast('تم نسخ ملخص الاستحقاقات إلى الحافظة.');
    } catch {
      onToast('تعذر النسخ التلقائي إلى الحافظة.');
    }
  };

  return (
    <div className="space-y-6">
      {/* Header Row */}
      <div className="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[var(--text-primary)]">
            لوحة المتابعة
          </h1>
          <p className="mt-1 text-sm text-[var(--text-secondary)]">
            ملخص الاستحقاقات القادمة، الغرامات التي يمكن تفاديها، وخطة السيولة الشهرية.
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <button
            type="button"
            onClick={handleCopySummary}
            className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 text-xs font-medium text-[var(--text-secondary)] transition-colors hover:border-[var(--border-strong)] hover:text-[var(--text-primary)]"
          >
            <Copy className="h-3.5 w-3.5" />
            نسخ الملخص
          </button>
          <button
            type="button"
            onClick={onOpenCalendarSync}
            className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 text-xs font-medium text-[var(--text-secondary)] transition-colors hover:border-[var(--border-strong)] hover:text-[var(--text-primary)]"
          >
            <CalendarPlus className="h-3.5 w-3.5" />
            مزامنة للتقويم
          </button>
          <button
            type="button"
            onClick={onAddNew}
            className="inline-flex items-center gap-1.5 rounded-lg bg-[var(--accent-primary)] px-3.5 py-2 text-xs font-semibold text-white transition-colors hover:bg-[var(--accent-primary-hover)]"
          >
            <Plus className="h-4 w-4" />
            وثيقة جديدة
          </button>
        </div>
      </div>

      {/* 6-Month Passport Travel Rule Banner */}
      {stats.passportAlerts.length > 0 && (
        <div className="flex flex-col gap-3 rounded-xl border border-[var(--border-strong)] bg-[var(--status-warning-soft)] p-4 sm:flex-row sm:items-center sm:justify-between">
          <div className="flex items-start gap-3">
            <Plane className="mt-0.5 h-5 w-5 shrink-0 text-[var(--status-warning)]" />
            <div>
              <p className="text-sm font-semibold text-[var(--text-primary)]">
                تنبيه قاعدة السفر (6 أشهر صلاحية لجواز السفر)
              </p>
              <p className="mt-0.5 text-xs text-[var(--text-secondary)]">
                {stats.passportAlerts.map((p) => (
                  <span key={p.id} className="ml-2">
                    {p.title} ({p.holder}):{' '}
                    <strong className="tabular-nums text-[var(--text-primary)]">
                      {formatDaysRemainingLabel(p.daysRemaining)}
                    </strong>
                    .
                  </span>
                ))}{' '}
                تشترط أغلب الدول بقاء 180 يومًا على الأقل في صلاحية الجواز عند السفر.
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={() => onNavigate('readiness')}
            className="inline-flex shrink-0 items-center gap-1 text-xs font-semibold text-[var(--accent-primary)] hover:underline"
          >
            فحص الجاهزية
            <ArrowUpLeft className="h-3.5 w-3.5" />
          </button>
        </div>
      )}

      {/* 4 KPI Strip */}
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="flex items-center justify-between text-xs font-medium text-[var(--text-muted)]">
            <span>عاجل ومنتهي</span>
            <span
              className={`h-2 w-2 rounded-full ${
                stats.urgentOrExpired.length > 0
                  ? 'bg-[var(--status-danger)]'
                  : 'bg-[var(--status-safe)]'
              }`}
            />
          </div>
          <div className="mt-2 flex items-baseline gap-2">
            <span className="tabular-nums text-3xl font-bold text-[var(--text-primary)]">
              {stats.urgentOrExpired.length}
            </span>
            <span className="text-xs text-[var(--text-muted)]">
              من أصل {documents.length} وثيقة
            </span>
          </div>
        </div>

        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="flex items-center justify-between text-xs font-medium text-[var(--text-muted)]">
            <span>غرامات يمكن تفاديها</span>
            <AlertTriangle className="h-3.5 w-3.5 text-[var(--status-warning)]" />
          </div>
          <div className="mt-2">
            <span className="tabular-nums text-2xl font-bold text-[var(--text-primary)]">
              {formatCurrency(stats.avoidablePenalties, settings.currency)}
            </span>
            <p className="mt-0.5 text-xs text-[var(--text-muted)]">
              بالتجديد قبل انتهاء المهلة
            </p>
          </div>
        </div>

        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="flex items-center justify-between text-xs font-medium text-[var(--text-muted)]">
            <span>مستحق خلال 30 يومًا</span>
            <span className="tabular-nums text-xs text-[var(--text-secondary)]">
              {stats.due30Count} التزام
            </span>
          </div>
          <div className="mt-2">
            <span className="tabular-nums text-2xl font-bold text-[var(--text-primary)]">
              {formatCurrency(stats.due30Cost, settings.currency)}
            </span>
            <p className="mt-0.5 text-xs text-[var(--text-muted)]">
              التكلفة التقديرية القريبة
            </p>
          </div>
        </div>

        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="flex items-center justify-between text-xs font-medium text-[var(--text-muted)]">
            <span>الادخار الشهري المقترح</span>
            <button
              type="button"
              onClick={() => onNavigate('financial')}
              className="text-[11px] font-medium text-[var(--accent-primary)] hover:underline"
            >
              التفاصيل
            </button>
          </div>
          <div className="mt-2">
            <span className="tabular-nums text-2xl font-bold text-[var(--accent-primary)]">
              {formatCurrency(stats.monthlyReserve, settings.currency)}
            </span>
            <p className="mt-0.5 text-xs text-[var(--text-muted)] tabular-nums">
              لتغطية {formatCurrency(stats.yearlyTotal, settings.currency)} سنويًا
            </p>
          </div>
        </div>
      </div>

      {/* Main Split: Urgent Action Queue + 6-Month Mini Forecast */}
      <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
        {/* Urgent Queue */}
        <section className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] lg:col-span-7">
          <div className="flex items-center justify-between border-b border-[var(--border-subtle)] px-5 py-3.5">
            <div>
              <h2 className="text-sm font-bold text-[var(--text-primary)]">
                قائمة الإجراءات القريبة
              </h2>
              <p className="text-xs text-[var(--text-muted)]">
                مرتبة حسب الأقرب انتهاءً — بادر بالتجديد أو افتح البوابة الرسمية مباشرة
              </p>
            </div>
            <span className="tabular-nums text-xs font-medium text-[var(--text-muted)]">
              {urgentQueue.length} عنصر
            </span>
          </div>

          {urgentQueue.length === 0 ? (
            <div className="flex flex-col items-center justify-center px-6 py-12 text-center">
              <CheckCircle2 className="h-9 w-9 text-[var(--status-safe)]" />
              <p className="mt-3 text-sm font-semibold text-[var(--text-primary)]">
                وضعك ممتاز ومطمئن
              </p>
              <p className="mt-1 max-w-xs text-xs text-[var(--text-muted)]">
                لا توجد وثائق منتهية أو قريبة الانتهاء حاليًا ضمن فترة التذكير.
              </p>
            </div>
          ) : (
            <div className="divide-y divide-[var(--border-subtle)]">
              {urgentQueue.map((doc) => {
                const safeUrl = sanitizeExternalUrl(doc.renewalUrl);
                return (
                  <div
                    key={doc.id}
                    className="flex flex-col gap-3 px-5 py-3.5 transition-colors hover:bg-[var(--bg-surface-hover)] sm:flex-row sm:items-center sm:justify-between"
                  >
                    <button
                      type="button"
                      onClick={() => onOpenDetail(doc)}
                      className="min-w-0 flex-1 text-right"
                    >
                      <div className="flex items-center gap-2">
                        <span
                          className={`h-2 w-2 shrink-0 rounded-full ${STATUS_DOT[doc.status]}`}
                        />
                        <span className="truncate text-sm font-semibold text-[var(--text-primary)]">
                          {doc.title}
                        </span>
                      </div>
                      <div className="mt-1 flex flex-wrap items-center gap-x-2 gap-y-0.5 text-xs text-[var(--text-muted)]">
                        <span>{doc.holder}</span>
                        <span>·</span>
                        <span>{CATEGORY_LABELS[doc.category]}</span>
                        <span>·</span>
                        <span className="tabular-nums">
                          {formatGregorianDate(doc.expiryDate)}
                        </span>
                        {settings.showHijriDates && (
                          <>
                            <span>·</span>
                            <span className="tabular-nums">
                              {formatHijriDate(doc.expiryDate)}
                            </span>
                          </>
                        )}
                      </div>
                    </button>

                    <div className="flex shrink-0 items-center justify-between gap-3 sm:justify-end">
                      <div className="text-left">
                        <div
                          className={`tabular-nums text-xs font-bold ${STATUS_TEXT[doc.status]}`}
                        >
                          {formatDaysRemainingLabel(doc.daysRemaining)}
                        </div>
                        {doc.latePenalty && doc.latePenalty > 0 ? (
                          <div className="tabular-nums text-[11px] text-[var(--text-muted)]">
                            غرامة: {formatCurrency(doc.latePenalty, settings.currency)}
                          </div>
                        ) : doc.estimatedCost > 0 ? (
                          <div className="tabular-nums text-[11px] text-[var(--text-muted)]">
                            {formatCurrency(doc.estimatedCost, settings.currency)}
                          </div>
                        ) : null}
                      </div>

                      <div className="flex items-center gap-1.5">
                        {safeUrl && (
                          <a
                            href={safeUrl}
                            target="_blank"
                            rel="noopener noreferrer"
                            title="فتح بوابة التجديد الرسمية"
                            className="inline-flex h-8 w-8 items-center justify-center rounded-lg border border-[var(--border-subtle)] text-[var(--text-secondary)] transition-colors hover:border-[var(--border-strong)] hover:text-[var(--accent-primary)]"
                          >
                            <ExternalLink className="h-3.5 w-3.5" />
                          </a>
                        )}
                        <button
                          type="button"
                          onClick={() => onQuickRenew(doc)}
                          className="inline-flex items-center gap-1 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-2.5 py-1.5 text-xs font-semibold text-[var(--text-primary)] transition-colors hover:border-[var(--accent-primary)] hover:text-[var(--accent-primary)]"
                        >
                          <RefreshCw className="h-3 w-3" />
                          تجديد
                        </button>
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </section>

        {/* 6-Month Mini Forecast */}
        <section className="flex flex-col rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] lg:col-span-5">
          <div className="flex items-center justify-between border-b border-[var(--border-subtle)] px-5 py-3.5">
            <div>
              <h2 className="text-sm font-bold text-[var(--text-primary)]">
                توقعات الأشهر الستة القادمة
              </h2>
              <p className="text-xs text-[var(--text-muted)]">
                توزيع التكاليف المتكررة والالتزامات القادمة
              </p>
            </div>
            <button
              type="button"
              onClick={() => onNavigate('financial')}
              className="inline-flex items-center gap-1 text-xs font-semibold text-[var(--accent-primary)] hover:underline"
            >
              صندوق التجديدات
              <ArrowUpLeft className="h-3.5 w-3.5" />
            </button>
          </div>

          <div className="flex flex-1 flex-col justify-between p-5">
            <div className="grid grid-cols-6 items-end gap-2.5 pt-4">
              {stats.forecast6.map((bucket) => {
                const heightPct =
                  bucket.totalCost > 0
                    ? Math.max(12, Math.round((bucket.totalCost / maxForecast6) * 100))
                    : 4;
                return (
                  <div key={bucket.key} className="flex flex-col items-center gap-2">
                    <span className="tabular-nums text-[11px] font-medium text-[var(--text-secondary)]">
                      {bucket.totalCost > 0
                        ? new Intl.NumberFormat('en-US', {
                            notation: 'compact',
                            maximumFractionDigits: 1,
                          }).format(bucket.totalCost)
                        : '0'}
                    </span>
                    <div className="flex h-32 w-full items-end rounded-md bg-[var(--bg-subtle)] p-1">
                      <div
                        className={`w-full rounded-sm transition-all ${
                          bucket.totalCost > 0
                            ? 'bg-[var(--accent-primary)]'
                            : 'bg-[var(--border-subtle)]'
                        }`}
                        style={{ height: `${heightPct}%` }}
                      />
                    </div>
                    <span className="truncate text-[11px] text-[var(--text-muted)]">
                      {bucket.shortLabel}
                    </span>
                  </div>
                );
              })}
            </div>

            <div className="mt-5 flex items-center justify-between border-t border-[var(--border-subtle)] pt-3.5 text-xs">
              <span className="text-[var(--text-secondary)]">
                إجمالي 6 أشهر قادمة
              </span>
              <span className="tabular-nums font-bold text-[var(--text-primary)]">
                {formatCurrency(
                  stats.forecast6.reduce((s, m) => s + m.totalCost, 0),
                  settings.currency
                )}
              </span>
            </div>
          </div>
        </section>
      </div>

      {/* Full Sorted Summary Table */}
      <section className="overflow-hidden rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
        <div className="flex items-center justify-between border-b border-[var(--border-subtle)] px-5 py-3.5">
          <h2 className="text-sm font-bold text-[var(--text-primary)]">
            جميع الوثائق والالتزامات
          </h2>
          <button
            type="button"
            onClick={() => onNavigate('documents')}
            className="text-xs font-semibold text-[var(--accent-primary)] hover:underline"
          >
            إدارة وبحث متقدم
          </button>
        </div>

        {documents.length === 0 ? (
          <div className="px-6 py-10 text-center text-sm text-[var(--text-muted)]">
            لا توجد وثائق مسجلة بعد. ابدأ بإضافة أول وثيقة من الزر بالأعلى.
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-right text-sm">
              <thead>
                <tr className="border-b border-[var(--border-subtle)] bg-[var(--bg-subtle)] text-xs font-semibold text-[var(--text-muted)]">
                  <th className="px-5 py-2.5">الوثيقة</th>
                  <th className="px-4 py-2.5">المالك والفئة</th>
                  <th className="px-4 py-2.5">تاريخ الانتهاء</th>
                  <th className="px-4 py-2.5">الحالة</th>
                  <th className="px-4 py-2.5">التكلفة</th>
                  <th className="px-5 py-2.5 text-left">إجراء</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[var(--border-subtle)]">
                {documents.map((doc) => (
                  <tr
                    key={doc.id}
                    onClick={() => onOpenDetail(doc)}
                    className="cursor-pointer transition-colors hover:bg-[var(--bg-surface-hover)]"
                  >
                    <td className="px-5 py-3 font-medium text-[var(--text-primary)]">
                      <div>{doc.title}</div>
                      {doc.issuer && (
                        <div className="text-xs text-[var(--text-muted)]">
                          {doc.issuer}
                        </div>
                      )}
                    </td>
                    <td className="px-4 py-3 text-xs text-[var(--text-secondary)]">
                      {doc.holder} · {CATEGORY_LABELS[doc.category]}
                    </td>
                    <td className="px-4 py-3 tabular-nums text-xs">
                      <div className="font-medium text-[var(--text-primary)]">
                        {formatGregorianDate(doc.expiryDate)}
                      </div>
                      {settings.showHijriDates && (
                        <div className="text-[var(--text-muted)]">
                          {formatHijriDate(doc.expiryDate)}
                        </div>
                      )}
                    </td>
                    <td className="px-4 py-3 text-xs">
                      <div className="flex items-center gap-1.5">
                        <span
                          className={`h-2 w-2 rounded-full ${STATUS_DOT[doc.status]}`}
                        />
                        <span
                          className={`font-semibold tabular-nums ${STATUS_TEXT[doc.status]}`}
                        >
                          {STATUS_LABEL[doc.status]} ·{' '}
                          {formatDaysRemainingLabel(doc.daysRemaining)}
                        </span>
                      </div>
                    </td>
                    <td className="px-4 py-3 tabular-nums text-xs font-medium text-[var(--text-primary)]">
                      {doc.estimatedCost > 0
                        ? formatCurrency(doc.estimatedCost, settings.currency)
                        : 'مجاني'}
                    </td>
                    <td
                      className="px-5 py-3 text-left"
                      onClick={(e) => e.stopPropagation()}
                    >
                      <button
                        type="button"
                        onClick={() => onQuickRenew(doc)}
                        className="text-xs font-semibold text-[var(--accent-primary)] hover:underline"
                      >
                        تجديد
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  );
};
