import React, { useMemo, useState } from 'react';
import {
  AlertTriangle,
  ArrowUpLeft,
  CalendarPlus,
  CheckCircle2,
  Copy,
  ExternalLink,
  HelpCircle,
  Plane,
  Plus,
  RefreshCw,
} from 'lucide-react';
import { DOCUMENT_PRESETS, getCategoryDisplayLabel } from '../data/presets';
import type {
  AppSettings,
  AppView,
  ComputedDocument,
  DocumentPreset,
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
  onAddWithPreset: (preset: DocumentPreset) => void;
  onOpenDetail: (doc: ComputedDocument) => void;
  onQuickRenew: (doc: ComputedDocument) => void;
  onOpenCalendarSync: () => void;
  onNavigate: (view: AppView) => void;
  onToast: (message: string) => void;
}

const STATUS_TEXT: Record<DocumentStatus, string> = {
  expired: 'text-[var(--status-danger)]',
  urgent: 'text-[var(--status-danger)]',
  warning: 'text-[var(--status-warning)]',
  safe: 'text-[var(--status-safe)]',
};

const STATUS_LABEL: Record<DocumentStatus, string> = {
  expired: 'منتهية — تحتاج تجديد فوري',
  urgent: 'عاجل جداً',
  warning: 'اقترب موعدها',
  safe: 'سارية ومطمئنة',
};

const GUIDE_STORAGE_KEY = 'wathaiqi:hide-guide:v1';

export const OverviewView: React.FC<OverviewViewProps> = ({
  documents,
  settings,
  onAddNew,
  onAddWithPreset,
  onOpenDetail,
  onQuickRenew,
  onOpenCalendarSync,
  onNavigate,
  onToast,
}) => {
  const [showGuide, setShowGuide] = useState<boolean>(() => {
    try {
      return localStorage.getItem(GUIDE_STORAGE_KEY) !== '1';
    } catch {
      return true;
    }
  });

  const toggleGuide = () => {
    setShowGuide((prev) => {
      const next = !prev;
      try {
        localStorage.setItem(GUIDE_STORAGE_KEY, next ? '0' : '1');
      } catch {
        // Ignore
      }
      return next;
    });
  };

  const stats = useMemo(() => {
    const urgentOrExpired = documents.filter(
      (d) => d.status === 'expired' || d.status === 'urgent'
    );
    const warningDocs = documents.filter((d) => d.status === 'warning');
    const safeDocs = documents.filter((d) => d.status === 'safe');
    const avoidablePenalties = documents
      .filter(
        (d) =>
          d.status === 'expired' ||
          d.status === 'urgent' ||
          d.status === 'warning'
      )
      .reduce((sum, d) => sum + (d.latePenalty || 0), 0);

    const forecast12 = build12MonthForecast(documents, 12);
    const yearlyTotal = forecast12.reduce((sum, b) => sum + b.totalCost, 0);
    const monthlyReserve = Math.ceil(yearlyTotal / 12);

    const passportAlerts = documents.filter(
      (d) => isPassportDocument(d) && d.daysRemaining <= 180
    );

    return {
      urgentOrExpired,
      warningCount: warningDocs.length,
      safeCount: safeDocs.length,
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
            الرئيسية — ملخص وثائقي
          </h1>
          <p className="mt-1 text-sm text-[var(--text-secondary)]">
            نظرة فورية على حالة وثائقك، المواعيد العاجلة، والادخار الشهري المطلوب للتجديدات.
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <a
            href="#quick-presets-section"
            className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 text-xs font-semibold text-[var(--accent-primary)] transition-colors hover:border-[var(--accent-primary)] hover:bg-[var(--accent-primary-soft)] whitespace-nowrap shrink-0"
          >
            <Plus className="h-3.5 w-3.5" />
            قوالب سريعة
          </a>
          <button
            type="button"
            onClick={toggleGuide}
            className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 text-xs font-semibold text-[var(--text-secondary)] transition-colors hover:border-[var(--border-strong)] hover:text-[var(--text-primary)] whitespace-nowrap shrink-0"
          >
            <HelpCircle className="h-3.5 w-3.5" />
            {showGuide ? 'إخفاء التعليمات' : 'تعليمات الاستخدام'}
          </button>
          <button
            type="button"
            onClick={handleCopySummary}
            className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 text-xs font-medium text-[var(--text-secondary)] transition-colors hover:border-[var(--border-strong)] hover:text-[var(--text-primary)] whitespace-nowrap shrink-0"
          >
            <Copy className="h-3.5 w-3.5" />
            نسخ الملخص
          </button>
          <button
            type="button"
            onClick={onOpenCalendarSync}
            className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 text-xs font-medium text-[var(--text-secondary)] transition-colors hover:border-[var(--border-strong)] hover:text-[var(--text-primary)] whitespace-nowrap shrink-0"
          >
            <CalendarPlus className="h-3.5 w-3.5" />
            إضافة للتقويم
          </button>
          <button
            type="button"
            onClick={onAddNew}
            className="inline-flex items-center gap-1.5 rounded-lg bg-[var(--accent-primary)] px-4 py-2 text-xs font-bold text-white transition-colors hover:bg-[var(--accent-primary-hover)] whitespace-nowrap shrink-0"
          >
            <Plus className="h-4 w-4" />
            إضافة وثيقة جديدة
          </button>
        </div>
      </div>

      {/* 1. Immediate Top: 4 Clear Plain-Language Summary Cards */}
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="flex items-center justify-between text-xs font-bold text-[var(--status-danger)]">
            <span>تحتاج تجديد الآن (عاجلة/منتهية)</span>
            <AlertTriangle className="h-4 w-4 shrink-0" />
          </div>
          <div className="mt-2 flex items-baseline gap-2">
            <span className="tabular-nums text-3xl font-bold text-[var(--text-primary)]">
              {stats.urgentOrExpired.length}
            </span>
            <span className="text-xs text-[var(--text-muted)]">
              وثيقة من أصل {documents.length}
            </span>
          </div>
          <p className="mt-1 text-xs text-[var(--text-muted)]">
            وثائق انتهت أو باقي عليها أقل من {settings.urgentThresholdDays} يوماً
          </p>
        </div>

        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="flex items-center justify-between text-xs font-bold text-[var(--status-warning)]">
            <span>اقترب موعدها (تنبيه مبكر)</span>
            <span className="tabular-nums text-xs text-[var(--text-secondary)]">
              للتجهيز المبكر
            </span>
          </div>
          <div className="mt-2 flex items-baseline gap-2">
            <span className="tabular-nums text-3xl font-bold text-[var(--text-primary)]">
              {stats.warningCount}
            </span>
            <span className="text-xs text-[var(--text-muted)]">
              وثيقة قريبة
            </span>
          </div>
          <p className="mt-1 text-xs text-[var(--text-muted)]">
            غرامات تأخير يمكنك تفاديها:{' '}
            <strong className="tabular-nums text-[var(--text-primary)]">
              {formatCurrency(stats.avoidablePenalties, settings.currency)}
            </strong>
          </p>
        </div>

        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="flex items-center justify-between text-xs font-bold text-[var(--status-safe)]">
            <span>سارية ومطمئنة</span>
            <CheckCircle2 className="h-4 w-4 shrink-0" />
          </div>
          <div className="mt-2 flex items-baseline gap-2">
            <span className="tabular-nums text-3xl font-bold text-[var(--text-primary)]">
              {stats.safeCount}
            </span>
            <span className="text-xs text-[var(--text-muted)]">
              وثيقة سارية
            </span>
          </div>
          <p className="mt-1 text-xs text-[var(--text-muted)]">
            صلاحيتها طويلة ولا تحتاج لأي إجراء حالياً
          </p>
        </div>

        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="flex items-center justify-between text-xs font-bold text-[var(--accent-primary)]">
            <span>كم أدخر شهرياً للتجديدات؟</span>
            <button
              type="button"
              onClick={() => onNavigate('financial')}
              className="text-[11px] font-semibold text-[var(--accent-primary)] hover:underline whitespace-nowrap"
            >
              فتح الحاسبة
            </button>
          </div>
          <div className="mt-2">
            <span className="tabular-nums text-2xl font-bold text-[var(--accent-primary)]">
              {formatCurrency(stats.monthlyReserve, settings.currency)}
            </span>
            <span className="mr-1 text-xs text-[var(--text-muted)]">/ شهرياً</span>
          </div>
          <p className="mt-1 text-xs text-[var(--text-muted)] tabular-nums">
            لتغطية إجمالي {formatCurrency(stats.yearlyTotal, settings.currency)} طوال السنة
          </p>
        </div>
      </div>

      {/* 6-Month Passport Travel Rule Banner */}
      {stats.passportAlerts.length > 0 && (
        <div className="flex flex-col gap-3 rounded-xl border border-[var(--border-strong)] bg-[var(--status-warning-soft)] p-4 sm:flex-row sm:items-center sm:justify-between">
          <div className="flex items-start gap-3">
            <Plane className="mt-0.5 h-5 w-5 shrink-0 text-[var(--status-warning)]" />
            <div>
              <p className="text-sm font-semibold text-[var(--text-primary)]">
                تنبيه السفر الدولي: صلاحية جواز السفر أقل من 6 أشهر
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
                تشترط أغلب الدول بقاء 180 يوماً على الأقل في الجواز للسماح بالسفر.
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={() => onNavigate('readiness')}
            className="inline-flex shrink-0 items-center gap-1 text-xs font-semibold text-[var(--accent-primary)] hover:underline whitespace-nowrap"
          >
            فتح فحص السفر والطوارئ
            <ArrowUpLeft className="h-3.5 w-3.5" />
          </button>
        </div>
      )}

      {/* Main Split: Urgent Action Queue + 6-Month Mini Forecast */}
      <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
        {/* Urgent Queue */}
        <section className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] lg:col-span-7">
          <div className="flex items-center justify-between border-b border-[var(--border-subtle)] px-5 py-4">
            <div>
              <h2 className="text-sm font-bold text-[var(--text-primary)]">
                الوثائق التي تحتاج انتباهك قريباً
              </h2>
              <p className="text-xs text-[var(--text-muted)]">
                اضغط على اسم الوثيقة لعرض خطوات التجديد، أو اضغط «تسجيل التجديد» بعد تجديدها
              </p>
            </div>
            <span className="tabular-nums text-xs font-semibold text-[var(--text-muted)] whitespace-nowrap">
              {urgentQueue.length} وثيقة
            </span>
          </div>

          {urgentQueue.length === 0 ? (
            <div className="flex flex-col items-center justify-center px-6 py-12 text-center">
              <CheckCircle2 className="h-9 w-9 text-[var(--status-safe)]" />
              <p className="mt-3 text-sm font-semibold text-[var(--text-primary)]">
                كل وثائقك سارية ولا يوجد أي التزام عاجل!
              </p>
              <p className="mt-1 max-w-xs text-xs text-[var(--text-muted)]">
                جميع الوثائق المسجلة لديك بعيدة عن تاريخ الانتهاء حالياً.
              </p>
            </div>
          ) : (
            <div className="divide-y divide-[var(--border-subtle)]">
              {urgentQueue.map((doc) => {
                const safeUrl = sanitizeExternalUrl(doc.renewalUrl);
                return (
                  <div
                    key={doc.id}
                    className="flex flex-col gap-3 px-5 py-4 transition-colors hover:bg-[var(--bg-surface-hover)] sm:flex-row sm:items-center sm:justify-between"
                  >
                    <button
                      type="button"
                      onClick={() => onOpenDetail(doc)}
                      className="min-w-0 flex-1 text-right"
                    >
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="truncate text-sm font-bold text-[var(--text-primary)]">
                          {doc.title}
                        </span>
                        <span className="text-xs text-[var(--text-muted)]">·</span>
                        <span
                          className={`text-xs font-bold ${STATUS_TEXT[doc.status]}`}
                        >
                          {STATUS_LABEL[doc.status]}
                        </span>
                      </div>
                      <div className="mt-1 flex flex-wrap items-center gap-x-2 gap-y-0.5 text-xs text-[var(--text-muted)]">
                        <span>المالك: {doc.holder}</span>
                        <span>·</span>
                        <span>{getCategoryDisplayLabel(doc)}</span>
                        {doc.reminderTime && (
                          <>
                            <span>·</span>
                            <span className="tabular-nums">الساعة {doc.reminderTime}</span>
                          </>
                        )}
                        <span>·</span>
                        <span className="tabular-nums">
                          ينتهي: {formatGregorianDate(doc.expiryDate)}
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
                        {doc.estimatedCost > 0 ? (
                          <div className="tabular-nums text-[11px] text-[var(--text-muted)]">
                            التكلفة: {formatCurrency(doc.estimatedCost, settings.currency)}
                          </div>
                        ) : (
                          <div className="text-[11px] text-[var(--text-muted)]">
                            تجديد مجاني
                          </div>
                        )}
                      </div>

                      <div className="flex items-center gap-1.5">
                        {safeUrl && (
                          <a
                            href={safeUrl}
                            target="_blank"
                            rel="noopener noreferrer"
                            title="فتح موقع التجديد الرسمي"
                            className="inline-flex h-8 w-8 items-center justify-center rounded-lg border border-[var(--border-subtle)] text-[var(--text-secondary)] transition-colors hover:border-[var(--border-strong)] hover:text-[var(--accent-primary)]"
                          >
                            <ExternalLink className="h-3.5 w-3.5" />
                          </a>
                        )}
                        <button
                          type="button"
                          onClick={() => onQuickRenew(doc)}
                          className="inline-flex items-center gap-1 rounded-lg bg-[var(--accent-primary)] px-3 py-1.5 text-xs font-semibold text-white transition-colors hover:bg-[var(--accent-primary-hover)] whitespace-nowrap shrink-0"
                        >
                          <RefreshCw className="h-3 w-3" />
                          تسجيل التجديد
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
          <div className="flex items-center justify-between border-b border-[var(--border-subtle)] px-5 py-4">
            <div>
              <h2 className="text-sm font-bold text-[var(--text-primary)]">
                مصاريف التجديد في الـ 6 أشهر القادمة
              </h2>
              <p className="text-xs text-[var(--text-muted)]">
                يوضح لك أي شهر ستكون فيه مصاريف التجديد مرتفعة لتستعد لها
              </p>
            </div>
            <button
              type="button"
              onClick={() => onNavigate('financial')}
              className="inline-flex items-center gap-1 text-xs font-semibold text-[var(--accent-primary)] hover:underline whitespace-nowrap shrink-0"
            >
              جدول 12 شهراً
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
                إجمالي مصاريف 6 أشهر قادمة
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
        <div className="flex items-center justify-between border-b border-[var(--border-subtle)] px-5 py-4">
          <div>
            <h2 className="text-sm font-bold text-[var(--text-primary)]">
              جدول جميع وثائقك مرتبة حسب الأقرب انتهاءً
            </h2>
            <p className="text-xs text-[var(--text-muted)]">
              اضغط على أي صف في الجدول لفتح تفاصيل الوثيقة، رقمها المرجعي، أو إرسال تذكير واتساب
            </p>
          </div>
          <button
            type="button"
            onClick={() => onNavigate('documents')}
            className="text-xs font-semibold text-[var(--accent-primary)] hover:underline whitespace-nowrap shrink-0"
          >
            بحث وتصفية متقدمة
          </button>
        </div>

        {documents.length === 0 ? (
          <div className="px-6 py-10 text-center text-sm text-[var(--text-muted)]">
            لا توجد وثائق مسجلة بعد. اختر أي قالب جاهز بالأعلى لإضافة أول وثيقة في ثوانٍ.
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-right text-sm">
              <thead>
                <tr className="border-b border-[var(--border-subtle)] bg-[var(--bg-subtle)] text-xs font-semibold text-[var(--text-muted)]">
                  <th className="px-5 py-2.5">اسم الوثيقة</th>
                  <th className="px-4 py-2.5">لمن تتبع / الفئة</th>
                  <th className="px-4 py-2.5">تاريخ الانتهاء</th>
                  <th className="px-4 py-2.5">الوقت المتبقي</th>
                  <th className="px-4 py-2.5">رسوم التجديد</th>
                  <th className="px-5 py-2.5 text-left">الإجراء</th>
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
                      <div className="font-bold">{doc.title}</div>
                      {doc.issuer && (
                        <div className="text-xs text-[var(--text-muted)]">
                          {doc.issuer}
                        </div>
                      )}
                    </td>
                    <td className="px-4 py-3 text-xs text-[var(--text-secondary)]">
                      {doc.holder} · {getCategoryDisplayLabel(doc)}
                      {doc.reminderTime ? ` · الساعة ${doc.reminderTime}` : ''}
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
                      <span
                        className={`font-bold tabular-nums ${STATUS_TEXT[doc.status]}`}
                      >
                        {STATUS_LABEL[doc.status]} ·{' '}
                        {formatDaysRemainingLabel(doc.daysRemaining)}
                      </span>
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
                        className="text-xs font-bold text-[var(--accent-primary)] hover:underline whitespace-nowrap"
                      >
                        تسجيل التجديد
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>

      {/* Quick 1-Tap Document Templates Strip (Relocated to bottom section) */}
      <section
        id="quick-presets-section"
        className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4"
      >
        <div className="flex flex-col gap-1 sm:flex-row sm:items-center sm:justify-between">
          <div>
            <h2 className="text-sm font-bold text-[var(--text-primary)]">
              إضافة سريعة بضغطة واحدة (قوالب جاهزة)
            </h2>
            <p className="text-xs text-[var(--text-muted)]">
              اختر نوع الوثيقة لتفتح لك استمارة جاهزة بكل بياناتها، ويتبقى عليك فقط تحديد تاريخ الانتهاء:
            </p>
          </div>
        </div>
        <div className="mt-3 flex flex-wrap items-center gap-2">
          {DOCUMENT_PRESETS.map((preset) => (
            <button
              key={preset.id}
              type="button"
              onClick={() => onAddWithPreset(preset)}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-xs font-semibold text-[var(--text-primary)] transition-colors hover:border-[var(--accent-primary)] hover:bg-[var(--accent-primary-soft)] hover:text-[var(--accent-primary)] whitespace-nowrap shrink-0"
            >
              <Plus className="h-3.5 w-3.5 text-[var(--accent-primary)]" />
              {preset.title}
            </button>
          ))}
          <button
            type="button"
            onClick={onAddNew}
            className="inline-flex items-center gap-1.5 rounded-lg border border-dashed border-[var(--border-strong)] px-3 py-2 text-xs font-semibold text-[var(--text-secondary)] transition-colors hover:border-[var(--accent-primary)] hover:text-[var(--accent-primary)] whitespace-nowrap shrink-0"
          >
            <Plus className="h-3.5 w-3.5" />
            وثيقة أخرى مخصصة...
          </button>
        </div>
      </section>

      {/* Step-by-Step Beginner Guide (Relocated to bottom / toggled via header) */}
      {showGuide && (
        <section className="rounded-xl border border-[var(--border-strong)] bg-[var(--accent-primary-soft)] p-5">
          <div className="flex items-center justify-between gap-2">
            <h2 className="text-sm font-bold text-[var(--text-primary)]">
              كيف يعمل تطبيق «وثائقي» في 3 خطوات بسيطة؟
            </h2>
            <button
              type="button"
              onClick={toggleGuide}
              className="text-xs font-semibold text-[var(--accent-primary)] hover:underline whitespace-nowrap shrink-0"
            >
              فهمت، إخفاء التعليمات
            </button>
          </div>
          <div className="mt-3 grid grid-cols-1 gap-4 md:grid-cols-3">
            <div className="border-t border-[var(--border-subtle)] pt-3 md:border-t-0 md:pt-0">
              <div className="text-xs font-bold text-[var(--accent-primary)]">
                01. أضف وثيقتك من قالب جاهز
              </div>
              <p className="mt-1 text-xs text-[var(--text-secondary)]">
                اضغط على أي قالب جاهز (مثل: جواز السفر، تأمين السيارة، عقد الإيجار) وحدد تاريخ انتهائها بالميلادي أو الهجري.
              </p>
            </div>
            <div className="border-t border-[var(--border-subtle)] pt-3 md:border-t-0 md:pt-0">
              <div className="text-xs font-bold text-[var(--accent-primary)]">
                02. تابِع ما اقترب موعده
              </div>
              <p className="mt-1 text-xs text-[var(--text-secondary)]">
                التطبيق يرتب وثائقك تلقائياً: فالأحمر يعني «منتهية أو عاجلة»، والبرتقالي «اقترب موعدها»، والأخضر «سارية ومطمئنة».
              </p>
            </div>
            <div className="border-t border-[var(--border-subtle)] pt-3 md:border-t-0 md:pt-0">
              <div className="text-xs font-bold text-[var(--accent-primary)]">
                03. جدّد بضغطة واعرف مصاريفك
              </div>
              <p className="mt-1 text-xs text-[var(--text-secondary)]">
                عند تجديد أي وثيقة اضغط زر «تسجيل التجديد» ليتم تمديد تاريخها تلقائياً، وافتح «حاسبة المصاريف» لتعرف كم تدخر شهرياً.
              </p>
            </div>
          </div>
        </section>
      )}
    </div>
  );
};
