import React, { useMemo, useState } from 'react';
import { ChevronDown, ChevronUp, Info, Printer, Wallet } from 'lucide-react';
import { CATEGORY_LABELS } from '../data/presets';
import type {
  AppSettings,
  ComputedDocument,
  DocumentCategory,
} from '../types/document';
import {
  build12MonthForecast,
  formatCurrency,
  formatGregorianDate,
} from '../utils/dates';

interface FinancialViewProps {
  documents: ComputedDocument[];
  settings: AppSettings;
  onOpenDetail: (doc: ComputedDocument) => void;
  onOpenDocuments?: () => void;
}

const BUFFER_OPTIONS = [
  { value: 0, label: '0% بدون زيادة' },
  { value: 0.1, label: '10% احتياط' },
  { value: 0.15, label: '15% أمان' },
];

export const FinancialView: React.FC<FinancialViewProps> = ({
  documents,
  settings,
  onOpenDetail,
  onOpenDocuments,
}) => {
  const [bufferRate, setBufferRate] = useState<number>(0.1);
  const [selectedMonthKey, setSelectedMonthKey] = useState<string | null>(null);
  const [showScheduleTable, setShowScheduleTable] = useState(false);

  const forecast = useMemo(
    () => build12MonthForecast(documents, 12),
    [documents]
  );

  const plan = useMemo(() => {
    const baseAnnualTotal = forecast.reduce((s, m) => s + m.totalCost, 0);
    const bufferedAnnualTotal = Math.ceil(baseAnnualTotal * (1 + bufferRate));
    const monthlyContribution = Math.ceil(bufferedAnnualTotal / 12);

    // Compute starting seed cushion needed so running sinking fund balance never goes negative
    let runningBalance = 0;
    let lowestPoint = 0;
    const schedule = forecast.map((bucket) => {
      runningBalance = runningBalance + monthlyContribution - bucket.totalCost;
      if (runningBalance < lowestPoint) {
        lowestPoint = runningBalance;
      }
      return {
        ...bucket,
        projectedRawBalance: runningBalance,
      };
    });

    const startingSeedCushion = lowestPoint < 0 ? Math.abs(lowestPoint) : 0;
    const scheduleWithSeed = schedule.map((row) => ({
      ...row,
      balanceWithSeed: row.projectedRawBalance + startingSeedCushion,
    }));

    const peakMonth = forecast.reduce(
      (max, curr) => (curr.totalCost > max.totalCost ? curr : max),
      forecast[0]
    );

    const categoryTotals = new Map<DocumentCategory, number>();
    for (const m of forecast) {
      for (const item of m.items) {
        categoryTotals.set(
          item.category,
          (categoryTotals.get(item.category) ?? 0) + item.cost
        );
      }
    }

    const categoriesSorted = Array.from(categoryTotals.entries())
      .map(([category, amount]) => ({
        category,
        amount,
        pct: baseAnnualTotal > 0 ? Math.round((amount / baseAnnualTotal) * 100) : 0,
      }))
      .sort((a, b) => b.amount - a.amount);

    return {
      baseAnnualTotal,
      bufferedAnnualTotal,
      monthlyContribution,
      startingSeedCushion,
      peakMonth,
      scheduleWithSeed,
      categoriesSorted,
    };
  }, [forecast, bufferRate]);

  const maxChartVal = useMemo(() => {
    return Math.max(
      ...forecast.map((m) => m.totalCost),
      plan.monthlyContribution,
      1
    );
  }, [forecast, plan.monthlyContribution]);

  const selectedBucket = useMemo(() => {
    if (!selectedMonthKey) return forecast[0];
    return forecast.find((m) => m.key === selectedMonthKey) ?? forecast[0];
  }, [forecast, selectedMonthKey]);

  const benchmarkBottomPct = Math.min(
    95,
    Math.max(5, Math.round((plan.monthlyContribution / maxChartVal) * 100))
  );

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="no-print flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[var(--text-primary)]">
            حاسبة المصاريف والادخار
          </h1>
          <p className="mt-1 text-sm text-[var(--text-secondary)]">
            اعرف كم تحتاج توفر كل شهر لتغطية كل تجديداتك وفواتيرك القادمة بدون مفاجآت.
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <div className="inline-flex rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-0.5">
            {BUFFER_OPTIONS.map((opt) => (
              <button
                key={opt.value}
                type="button"
                onClick={() => setBufferRate(opt.value)}
                className={`rounded-md px-2.5 py-1.5 text-xs font-semibold transition-colors ${
                  bufferRate === opt.value
                    ? 'bg-[var(--accent-primary)] text-white'
                    : 'text-[var(--text-secondary)] hover:text-[var(--text-primary)]'
                }`}
              >
                {opt.label}
              </button>
            ))}
          </div>
          <button
            type="button"
            onClick={() => window.print()}
            className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)]"
          >
            <Printer className="h-3.5 w-3.5" />
            طباعة الخطة (PDF)
          </button>
        </div>
      </div>

      {/* Simple How-it-works Explanation Banner */}
      <div className="no-print rounded-xl border border-[var(--border-strong)] bg-[var(--accent-primary-soft)] p-4">
        <div className="flex items-start gap-2.5">
          <Info className="mt-0.5 h-4 w-4 shrink-0 text-[var(--accent-primary)]" />
          <div className="flex-1 text-xs leading-relaxed text-[var(--text-secondary)]">
            <strong className="text-[var(--text-primary)]">
              كيف تعمل هذه الحاسبة؟{' '}
            </strong>
            تجمع تلقائياً «التكلفة التقديرية» لكل وثيقة أو فاتورة مسجلة عندك خلال الـ 12 شهراً القادمة، وتقسمها إلى قسط شهري ثابت.
            {plan.baseAnnualTotal === 0 && (
              <div className="mt-2 flex flex-wrap items-center justify-between gap-2 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2">
                <span className="font-semibold text-[var(--status-warning)]">
                  لم تدخل أي تكاليف حتى الآن — افتح أي وثيقة وحدد تكلفتها ليظهر الحساب هنا.
                </span>
                {onOpenDocuments && (
                  <button
                    type="button"
                    onClick={onOpenDocuments}
                    className="font-bold text-[var(--accent-primary)] hover:underline"
                  >
                    فتح قائمة الوثائق
                  </button>
                )}
              </div>
            )}
          </div>
        </div>
      </div>

      {/* 4 Financial KPIs */}
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="flex items-center justify-between text-xs font-bold text-[var(--accent-primary)]">
            <span>كم أُوفّر كل شهر؟</span>
            <Wallet className="h-4 w-4 shrink-0 text-[var(--accent-primary)]" />
          </div>
          <div className="mt-2 tabular-nums text-2xl font-bold text-[var(--accent-primary)]">
            {formatCurrency(plan.monthlyContribution, settings.currency)}
          </div>
          <p className="mt-0.5 text-xs text-[var(--text-muted)]">
            مبلغ شهري ثابت يغطي كل التزامات السنة
          </p>
        </div>

        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="text-xs font-bold text-[var(--text-secondary)]">
            مبلغ بداية احتياطي اليوم
          </div>
          <div className="mt-2 tabular-nums text-2xl font-bold text-[var(--text-primary)]">
            {formatCurrency(plan.startingSeedCushion, settings.currency)}
          </div>
          <p className="mt-0.5 text-xs text-[var(--text-muted)]">
            {plan.startingSeedCushion === 0
              ? 'لا تحتاج رصيد بداية — التوفير الشهري يكفي'
              : 'مبلغ جاهز اليوم لتغطية الفواتير القريبة جداً'}
          </p>
        </div>

        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="text-xs font-bold text-[var(--text-secondary)]">
            إجمالي مصاريف السنة
          </div>
          <div className="mt-2 tabular-nums text-2xl font-bold text-[var(--text-primary)]">
            {formatCurrency(plan.bufferedAnnualTotal, settings.currency)}
          </div>
          <p className="mt-0.5 tabular-nums text-xs text-[var(--text-muted)]">
            {bufferRate > 0
              ? `الأساس ${formatCurrency(plan.baseAnnualTotal, settings.currency)} + ${Math.round(bufferRate * 100)}% احتياط`
              : 'مجموع التكاليف بالضبط'}
          </p>
        </div>

        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="text-xs font-bold text-[var(--text-secondary)]">أثقل شهر في المصاريف</div>
          <div className="mt-2 tabular-nums text-2xl font-bold text-[var(--text-primary)]">
            {plan.peakMonth
              ? formatCurrency(plan.peakMonth.totalCost, settings.currency)
              : '0'}
          </div>
          <p className="mt-0.5 text-xs text-[var(--text-muted)]">
            {plan.peakMonth && plan.peakMonth.totalCost > 0
              ? `في شهر ${plan.peakMonth.label}`
              : 'لا توجد التزامات مسجلة'}
          </p>
        </div>
      </div>

      {/* 12-Month Bar Chart with Dashed Savings Benchmark Line */}
      <section className="no-print rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-5">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <h2 className="text-sm font-bold text-[var(--text-primary)]">
              توزيع مصاريفك على الـ 12 شهراً القادمة
            </h2>
            <p className="text-xs text-[var(--text-muted)]">
              اضغط على أي شهر لعرض ما ستدفعه فيه. البرتقالي يعني شهراً مصاريفه أعلى من الادخار الشهري.
            </p>
          </div>
          <div className="flex items-center gap-4 text-[11px] text-[var(--text-muted)]">
            <span className="inline-flex items-center gap-1.5">
              <span className="h-2.5 w-2.5 rounded-sm bg-[var(--accent-primary)]" />
              مصروف عادي
            </span>
            <span className="inline-flex items-center gap-1.5">
              <span className="w-4 border-t-2 border-dashed border-[var(--status-warning)]" />
              الادخار الشهري ({formatCurrency(plan.monthlyContribution, settings.currency)})
            </span>
          </div>
        </div>

        <div className="relative mt-6">
          {/* Dashed Benchmark Line */}
          <div
            className="pointer-events-none absolute inset-x-0 z-10 border-t-2 border-dashed border-[var(--status-warning)]/80"
            style={{ bottom: `calc(${benchmarkBottomPct}% * 0.72 + 28px)` }}
          />

          <div className="grid grid-cols-6 gap-2 sm:grid-cols-12">
            {forecast.map((bucket) => {
              const active = selectedBucket?.key === bucket.key;
              const barPct =
                bucket.totalCost > 0
                  ? Math.max(8, Math.round((bucket.totalCost / maxChartVal) * 100))
                  : 3;
              const isAboveMonthly = bucket.totalCost > plan.monthlyContribution;

              return (
                <button
                  key={bucket.key}
                  type="button"
                  onClick={() => setSelectedMonthKey(bucket.key)}
                  className={`flex flex-col items-center gap-1.5 rounded-lg p-1.5 transition-colors ${
                    active ? 'bg-[var(--accent-primary-soft)]' : 'hover:bg-[var(--bg-subtle)]'
                  }`}
                >
                  <span className="tabular-nums text-[10px] font-medium text-[var(--text-secondary)]">
                    {bucket.totalCost > 0
                      ? new Intl.NumberFormat('en-US', {
                          notation: 'compact',
                          maximumFractionDigits: 1,
                        }).format(bucket.totalCost)
                      : '0'}
                  </span>
                  <div className="flex h-36 w-full items-end rounded-md bg-[var(--bg-subtle)] p-1">
                    <div
                      className={`w-full rounded-sm transition-all ${
                        bucket.totalCost === 0
                          ? 'bg-[var(--border-subtle)]'
                          : isAboveMonthly
                          ? 'bg-[var(--status-warning)]'
                          : 'bg-[var(--accent-primary)]'
                      }`}
                      style={{ height: `${barPct}%` }}
                    />
                  </div>
                  <span
                    className={`truncate text-[10px] font-medium ${
                      active
                        ? 'font-bold text-[var(--accent-primary)]'
                        : 'text-[var(--text-muted)]'
                    }`}
                  >
                    {bucket.shortLabel}
                  </span>
                </button>
              );
            })}
          </div>
        </div>
      </section>

      {/* Month Drill-Down + Category Breakdown */}
      <div className="no-print grid grid-cols-1 gap-6 lg:grid-cols-12">
        {/* Selected Month Details */}
        <section className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] lg:col-span-7">
          <div className="flex items-center justify-between border-b border-[var(--border-subtle)] px-5 py-3.5">
            <div>
              <h2 className="text-sm font-bold text-[var(--text-primary)]">
                تفاصيل شهر {selectedBucket?.label}
              </h2>
              <p className="text-xs text-[var(--text-muted)]">
                {selectedBucket?.count ?? 0} التزام مستحق خلال هذا الشهر
              </p>
            </div>
            <span className="tabular-nums text-sm font-bold text-[var(--text-primary)]">
              {formatCurrency(selectedBucket?.totalCost ?? 0, settings.currency)}
            </span>
          </div>

          {!selectedBucket || selectedBucket.items.length === 0 ? (
            <div className="p-8 text-center text-xs text-[var(--text-muted)]">
              لا توجد مدفوعات مجدولة في هذا الشهر — فرصة ممتازة لتراكم رصيد صندوق التجديدات.
            </div>
          ) : (
            <div className="divide-y divide-[var(--border-subtle)]">
              {selectedBucket.items.map((item, idx) => {
                const matched = documents.find((d) => d.id === item.docId);
                return (
                  <button
                    key={`${item.docId}-${idx}`}
                    type="button"
                    onClick={() => matched && onOpenDetail(matched)}
                    className="flex w-full items-center justify-between gap-3 px-5 py-3 text-right transition-colors hover:bg-[var(--bg-surface-hover)]"
                  >
                    <div>
                      <div className="text-sm font-semibold text-[var(--text-primary)]">
                        {item.title}
                      </div>
                      <div className="text-xs text-[var(--text-muted)]">
                        {item.holder} · {CATEGORY_LABELS[item.category]} ·{' '}
                        <span className="tabular-nums">
                          {formatGregorianDate(item.dueDate)}
                        </span>
                      </div>
                    </div>
                    <span className="tabular-nums text-sm font-bold text-[var(--text-primary)]">
                      {formatCurrency(item.cost, settings.currency)}
                    </span>
                  </button>
                );
              })}
            </div>
          )}
        </section>

        {/* Category Breakdown */}
        <section className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-5 lg:col-span-5">
          <h2 className="text-sm font-bold text-[var(--text-primary)]">
            توزيع التكاليف حسب الفئة
          </h2>
          <p className="mt-0.5 text-xs text-[var(--text-muted)]">
            نسبة كل فئة من إجمالي تكاليف السنة القادمة
          </p>

          <div className="mt-4 space-y-3.5">
            {plan.categoriesSorted.length === 0 ? (
              <p className="py-6 text-center text-xs text-[var(--text-muted)]">
                لا توجد تكاليف مسجلة بعد.
              </p>
            ) : (
              plan.categoriesSorted.map((row) => (
                <div key={row.category}>
                  <div className="flex items-center justify-between text-xs">
                    <span className="font-medium text-[var(--text-primary)]">
                      {CATEGORY_LABELS[row.category]}
                    </span>
                    <span className="tabular-nums text-[var(--text-secondary)]">
                      {formatCurrency(row.amount, settings.currency)} ({row.pct}%)
                    </span>
                  </div>
                  <div className="mt-1.5 h-2 w-full overflow-hidden rounded-full bg-[var(--bg-subtle)]">
                    <div
                      className="h-full rounded-full bg-[var(--accent-primary)]"
                      style={{ width: `${Math.max(4, row.pct)}%` }}
                    />
                  </div>
                </div>
              ))
            )}
          </div>
        </section>
      </div>

      {/* Collapsible 12-Month Schedule Table */}
      <section className="print-surface overflow-hidden rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
        <button
          type="button"
          onClick={() => setShowScheduleTable((v) => !v)}
          className="no-print flex w-full items-center justify-between border-b border-[var(--border-subtle)] px-5 py-3.5 text-right hover:bg-[var(--bg-subtle)]"
        >
          <div>
            <h2 className="text-sm font-bold text-[var(--text-primary)]">
              جدول خطة الادخار الشهري (12 شهراً)
            </h2>
            <p className="text-xs text-[var(--text-muted)]">
              اضغط لعرض التفاصيل شهراً بشهر (الادخار، الاستحقاق، والرصيد المتبقي)
            </p>
          </div>
          {showScheduleTable ? (
            <ChevronUp className="h-4 w-4 text-[var(--text-secondary)]" />
          ) : (
            <ChevronDown className="h-4 w-4 text-[var(--text-secondary)]" />
          )}
        </button>
        <div className={showScheduleTable ? 'overflow-x-auto' : 'hidden print:block overflow-x-auto'}>
          <div className="hidden print:block border-b border-[var(--border-subtle)] px-5 py-3">
            <h2 className="text-sm font-bold text-[var(--text-primary)]">
              جدول خطة الادخار الشهري (12 شهراً)
            </h2>
          </div>
          <table className="w-full text-right text-xs">
            <thead>
              <tr className="border-b border-[var(--border-subtle)] bg-[var(--bg-subtle)] text-[var(--text-muted)]">
                <th className="px-5 py-2.5 font-semibold">الشهر</th>
                <th className="px-4 py-2.5 font-semibold">عدد الالتزامات</th>
                <th className="px-4 py-2.5 font-semibold">الادخار الشهري</th>
                <th className="px-4 py-2.5 font-semibold">المدفوعات</th>
                <th className="px-5 py-2.5 font-semibold">الرصيد المتبقي</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[var(--border-subtle)]">
              {plan.scheduleWithSeed.map((row) => (
                <tr key={row.key}>
                  <td className="px-5 py-2.5 font-semibold text-[var(--text-primary)]">
                    {row.label}
                  </td>
                  <td className="px-4 py-2.5 tabular-nums text-[var(--text-secondary)]">
                    {row.count}
                  </td>
                  <td className="px-4 py-2.5 tabular-nums text-[var(--status-safe)]">
                    +{formatCurrency(plan.monthlyContribution, settings.currency)}
                  </td>
                  <td className="px-4 py-2.5 tabular-nums text-[var(--text-primary)]">
                    {row.totalCost > 0
                      ? `-${formatCurrency(row.totalCost, settings.currency)}`
                      : '0'}
                  </td>
                  <td className="px-5 py-2.5 tabular-nums font-bold text-[var(--text-primary)]">
                    {formatCurrency(row.balanceWithSeed, settings.currency)}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  );
};
