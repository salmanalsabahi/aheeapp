import React, { useMemo, useState } from 'react';
import {
  Car,
  CheckCircle2,
  Copy,
  Eye,
  EyeOff,
  Home,
  Plane,
  Printer,
  ShieldCheck,
  User,
} from 'lucide-react';
import { CATEGORY_LABELS } from '../data/presets';
import type { AppSettings, ComputedDocument } from '../types/document';
import {
  formatDaysRemainingLabel,
  formatGregorianDate,
  formatHijriDate,
  isPassportDocument,
  maskDocumentNumber,
} from '../utils/dates';

interface ReadinessViewProps {
  documents: ComputedDocument[];
  settings: AppSettings;
  onOpenDetail: (doc: ComputedDocument) => void;
  onToast: (message: string) => void;
}

interface GaugeProps {
  label: string;
  subtitle: string;
  score: number;
  icon: React.ReactNode;
}

const RadialGauge: React.FC<GaugeProps> = ({ label, subtitle, score, icon }) => {
  const clamped = Math.max(0, Math.min(100, Math.round(score)));
  const radius = 34;
  const circumference = 2 * Math.PI * radius;
  const offset = circumference - (clamped / 100) * circumference;

  const strokeColor =
    clamped >= 80
      ? 'var(--status-safe)'
      : clamped >= 50
      ? 'var(--status-warning)'
      : 'var(--status-danger)';

  return (
    <div className="flex items-center gap-4 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
      <div className="relative h-20 w-20 shrink-0">
        <svg className="h-20 w-20 -rotate-90" viewBox="0 0 84 84">
          <circle
            cx="42"
            cy="42"
            r={radius}
            fill="none"
            stroke="var(--border-subtle)"
            strokeWidth="6"
          />
          <circle
            cx="42"
            cy="42"
            r={radius}
            fill="none"
            stroke={strokeColor}
            strokeWidth="6"
            strokeLinecap="round"
            strokeDasharray={circumference}
            strokeDashoffset={offset}
            className="transition-all duration-500"
          />
        </svg>
        <div className="absolute inset-0 flex items-center justify-center">
          <span className="tabular-nums text-base font-bold text-[var(--text-primary)]">
            {clamped}%
          </span>
        </div>
      </div>
      <div className="min-w-0 flex-1">
        <div className="flex items-center gap-1.5 text-[var(--text-muted)]">
          {icon}
          <span className="truncate text-xs font-semibold text-[var(--text-primary)]">
            {label}
          </span>
        </div>
        <p className="mt-1 text-xs text-[var(--text-muted)]">{subtitle}</p>
      </div>
    </div>
  );
};

function computeScore(docs: ComputedDocument[], minSafeDays?: number): number {
  if (docs.length === 0) return 100;
  let total = 0;
  for (const d of docs) {
    if (minSafeDays !== undefined) {
      if (d.daysRemaining >= minSafeDays) total += 100;
      else if (d.daysRemaining > 90) total += 65;
      else if (d.daysRemaining > 0) total += 30;
      else total += 0;
    } else {
      if (d.status === 'safe') total += 100;
      else if (d.status === 'warning') total += 70;
      else if (d.status === 'urgent') total += 30;
      else total += 0;
    }
  }
  return Math.round(total / docs.length);
}

export const ReadinessView: React.FC<ReadinessViewProps> = ({
  documents,
  settings,
  onOpenDetail,
  onToast,
}) => {
  const [maskNumbers, setMaskNumbers] = useState(true);

  const readiness = useMemo(() => {
    const passports = documents.filter((d) => isPassportDocument(d));
    const vehicleDocs = documents.filter((d) => d.category === 'vehicle');
    const homeIdentityDocs = documents.filter(
      (d) => d.category === 'identity' || d.category === 'housing'
    );

    const overallScore = computeScore(documents);
    const travelScore =
      passports.length > 0 ? computeScore(passports, 180) : overallScore;
    const vehicleScore = computeScore(vehicleDocs);
    const homeScore = computeScore(homeIdentityDocs);

    const byHolder = new Map<string, ComputedDocument[]>();
    for (const d of documents) {
      const key = d.holder || 'غير مصنف';
      const arr = byHolder.get(key) ?? [];
      arr.push(d);
      byHolder.set(key, arr);
    }

    const holderProfiles = Array.from(byHolder.entries()).map(([holder, docs]) => {
      const urgentCount = docs.filter(
        (x) => x.status === 'expired' || x.status === 'urgent'
      ).length;
      const score = computeScore(docs);
      const nextDue = [...docs].sort((a, b) => a.daysRemaining - b.daysRemaining)[0];
      return { holder, docs, urgentCount, score, nextDue };
    });

    const criticalEmergencyDocs = documents.filter(
      (d) =>
        d.category === 'identity' ||
        d.category === 'vehicle' ||
        d.category === 'housing'
    );

    return {
      passports,
      vehicleDocs,
      homeIdentityDocs,
      overallScore,
      travelScore,
      vehicleScore,
      homeScore,
      holderProfiles,
      criticalEmergencyDocs,
    };
  }, [documents]);

  const handleCopyEmergencyCard = async () => {
    const lines = [
      'بطاقة الطوارئ المرجعية — وثائقي',
      `تاريخ الطباعة: ${formatGregorianDate(new Date().toISOString().slice(0, 10))}`,
      '',
    ];
    for (const doc of readiness.criticalEmergencyDocs) {
      lines.push(
        `• ${doc.title} (${doc.holder}) | الرقم: ${maskDocumentNumber(
          doc.documentNumber,
          maskNumbers
        )} | الانتهاء: ${formatGregorianDate(doc.expiryDate)}`
      );
    }
    try {
      await navigator.clipboard.writeText(lines.join('\n'));
      onToast('تم نسخ بطاقة الطوارئ بنجاح.');
    } catch {
      onToast('تعذر النسخ التلقائي إلى الحافظة.');
    }
  };

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="no-print flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[var(--text-primary)]">
            الجاهزية والطوارئ
          </h1>
          <p className="mt-1 text-sm text-[var(--text-secondary)]">
            مؤشرات جاهزية السفر والمركبة والعائلة، مع بطاقة طوارئ قابلة للطباعة وإخفاء الأرقام.
          </p>
        </div>
      </div>

      {/* 4 Radial Gauges */}
      <div className="no-print grid grid-cols-1 gap-3 sm:grid-cols-2 xl:grid-cols-4">
        <RadialGauge
          label="الجاهزية العامة"
          subtitle={`${documents.filter((d) => d.status === 'safe').length} سارية من ${documents.length}`}
          score={readiness.overallScore}
          icon={<ShieldCheck className="h-4 w-4 text-[var(--accent-primary)]" />}
        />
        <RadialGauge
          label="جاهزية السفر (180 يوم)"
          subtitle={
            readiness.passports.length > 0
              ? `${readiness.passports.length} جواز سفر مسجل`
              : 'لا توجد جوازات مسجلة'
          }
          score={readiness.travelScore}
          icon={<Plane className="h-4 w-4 text-[var(--accent-primary)]" />}
        />
        <RadialGauge
          label="جاهزية المركبة"
          subtitle={`${readiness.vehicleDocs.length} وثيقة مرورية وتأمين`}
          score={readiness.vehicleScore}
          icon={<Car className="h-4 w-4 text-[var(--accent-primary)]" />}
        />
        <RadialGauge
          label="الهوية والسكن"
          subtitle={`${readiness.homeIdentityDocs.length} وثيقة أساسية`}
          score={readiness.homeScore}
          icon={<Home className="h-4 w-4 text-[var(--accent-primary)]" />}
        />
      </div>

      {/* Passport 6-Month Rule Checker + Holder Profiles */}
      <div className="no-print grid grid-cols-1 gap-6 lg:grid-cols-12">
        {/* Passport Check */}
        <section className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] lg:col-span-5">
          <div className="border-b border-[var(--border-subtle)] px-5 py-3.5">
            <h2 className="text-sm font-bold text-[var(--text-primary)]">
              فحص قاعدة السفر (6 أشهر للجواز)
            </h2>
            <p className="text-xs text-[var(--text-muted)]">
              تتطلب معظم الدول صلاحية لا تقل عن 180 يومًا قبل موعد السفر.
            </p>
          </div>
          {readiness.passports.length === 0 ? (
            <div className="p-6 text-center text-xs text-[var(--text-muted)]">
              لم يتم تسجيل أي جواز سفر بعد. أضف جواز سفرك لمتابعة شرط الـ 6 أشهر تلقائيًا.
            </div>
          ) : (
            <div className="divide-y divide-[var(--border-subtle)]">
              {readiness.passports.map((p) => {
                const travelReady = p.daysRemaining >= 180;
                return (
                  <button
                    key={p.id}
                    type="button"
                    onClick={() => onOpenDetail(p)}
                    className="flex w-full items-center justify-between gap-3 px-5 py-3.5 text-right transition-colors hover:bg-[var(--bg-surface-hover)]"
                  >
                    <div>
                      <div className="text-sm font-semibold text-[var(--text-primary)]">
                        {p.title} · {p.holder}
                      </div>
                      <div className="mt-0.5 tabular-nums text-xs text-[var(--text-muted)]">
                        ينتهي في {formatGregorianDate(p.expiryDate)}
                        {settings.showHijriDates
                          ? ` (${formatHijriDate(p.expiryDate)})`
                          : ''}
                      </div>
                    </div>
                    <div className="text-left">
                      <span
                        className={`inline-flex items-center gap-1 text-xs font-bold ${
                          travelReady
                            ? 'text-[var(--status-safe)]'
                            : 'text-[var(--status-warning)]'
                        }`}
                      >
                        {travelReady ? (
                          <CheckCircle2 className="h-3.5 w-3.5" />
                        ) : (
                          <Plane className="h-3.5 w-3.5" />
                        )}
                        {travelReady ? 'جاهز للسفر' : 'أقل من 6 أشهر'}
                      </span>
                      <div className="tabular-nums text-[11px] text-[var(--text-muted)]">
                        {formatDaysRemainingLabel(p.daysRemaining)}
                      </div>
                    </div>
                  </button>
                );
              })}
            </div>
          )}
        </section>

        {/* Family & Asset Holder Profiles */}
        <section className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] lg:col-span-7">
          <div className="border-b border-[var(--border-subtle)] px-5 py-3.5">
            <h2 className="text-sm font-bold text-[var(--text-primary)]">
              ملفات العائلة والأصول
            </h2>
            <p className="text-xs text-[var(--text-muted)]">
              مستوى الجاهزية حسب المالك (شخصي، المركبة، السكن، أفراد الأسرة)
            </p>
          </div>
          <div className="grid grid-cols-1 gap-3 p-4 sm:grid-cols-2">
            {readiness.holderProfiles.map((profile) => (
              <div
                key={profile.holder}
                className="rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] p-3.5"
              >
                <div className="flex items-center justify-between">
                  <div className="flex items-center gap-2">
                    <User className="h-4 w-4 text-[var(--accent-primary)]" />
                    <span className="text-sm font-bold text-[var(--text-primary)]">
                      {profile.holder}
                    </span>
                  </div>
                  <span className="tabular-nums text-xs font-bold text-[var(--accent-primary)]">
                    {profile.score}%
                  </span>
                </div>
                <div className="mt-2 h-1.5 w-full overflow-hidden rounded-full bg-[var(--border-subtle)]">
                  <div
                    className="h-full rounded-full bg-[var(--accent-primary)]"
                    style={{ width: `${profile.score}%` }}
                  />
                </div>
                <div className="mt-2.5 flex items-center justify-between text-[11px] text-[var(--text-muted)]">
                  <span className="tabular-nums">{profile.docs.length} وثيقة</span>
                  <span>
                    {profile.urgentCount > 0 ? (
                      <strong className="text-[var(--status-danger)]">
                        {profile.urgentCount} عاجل
                      </strong>
                    ) : (
                      'الوضع مستقر'
                    )}
                  </span>
                </div>
                {profile.nextDue && (
                  <button
                    type="button"
                    onClick={() => onOpenDetail(profile.nextDue)}
                    className="mt-2 block w-full truncate border-t border-[var(--border-subtle)] pt-2 text-right text-[11px] text-[var(--text-secondary)] hover:text-[var(--accent-primary)]"
                  >
                    الأقرب: {profile.nextDue.title} (
                    {formatDaysRemainingLabel(profile.nextDue.daysRemaining)})
                  </button>
                )}
              </div>
            ))}
          </div>
        </section>
      </div>

      {/* Printable Privacy-Masked Emergency Card */}
      <section className="print-surface rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
        <div className="flex flex-col gap-3 border-b border-[var(--border-subtle)] px-5 py-4 sm:flex-row sm:items-center sm:justify-between">
          <div>
            <h2 className="text-base font-bold text-[var(--text-primary)]">
              بطاقة الطوارئ المرجعية (قابلة للطباعة)
            </h2>
            <p className="text-xs text-[var(--text-muted)]">
              ملخص سريع لأرقام وتواريخ الوثائق الحيوية لحالات السفر أو الطوارئ.
            </p>
          </div>
          <div className="no-print flex flex-wrap items-center gap-2">
            <button
              type="button"
              onClick={() => setMaskNumbers((prev) => !prev)}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-1.5 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)]"
            >
              {maskNumbers ? (
                <>
                  <Eye className="h-3.5 w-3.5" />
                  إظهار الأرقام الكاملة
                </>
              ) : (
                <>
                  <EyeOff className="h-3.5 w-3.5" />
                  إخفاء الأرقام للخصوصية
                </>
              )}
            </button>
            <button
              type="button"
              onClick={handleCopyEmergencyCard}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-1.5 text-xs font-medium text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
            >
              <Copy className="h-3.5 w-3.5" />
              نسخ
            </button>
            <button
              type="button"
              onClick={() => window.print()}
              className="inline-flex items-center gap-1.5 rounded-lg bg-[var(--accent-primary)] px-3.5 py-1.5 text-xs font-semibold text-white hover:bg-[var(--accent-primary-hover)]"
            >
              <Printer className="h-3.5 w-3.5" />
              طباعة / PDF
            </button>
          </div>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-right text-xs">
            <thead>
              <tr className="border-b border-[var(--border-subtle)] bg-[var(--bg-subtle)] text-[var(--text-muted)]">
                <th className="px-5 py-2.5 font-semibold">الوثيقة</th>
                <th className="px-4 py-2.5 font-semibold">المالك والفئة</th>
                <th className="px-4 py-2.5 font-semibold">الرقم المرجعي</th>
                <th className="px-4 py-2.5 font-semibold">الجهة المصدرة</th>
                <th className="px-5 py-2.5 font-semibold">تاريخ الانتهاء</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[var(--border-subtle)]">
              {readiness.criticalEmergencyDocs.map((doc) => (
                <tr key={doc.id}>
                  <td className="px-5 py-3 font-semibold text-[var(--text-primary)]">
                    {doc.title}
                  </td>
                  <td className="px-4 py-3 text-[var(--text-secondary)]">
                    {doc.holder} · {CATEGORY_LABELS[doc.category]}
                  </td>
                  <td className="px-4 py-3 font-mono tabular-nums text-[var(--text-primary)]">
                    {maskDocumentNumber(doc.documentNumber, maskNumbers)}
                  </td>
                  <td className="px-4 py-3 text-[var(--text-secondary)]">
                    {doc.issuer || '—'}
                  </td>
                  <td className="px-5 py-3 tabular-nums text-[var(--text-primary)]">
                    {formatGregorianDate(doc.expiryDate)}
                    {settings.showHijriDates
                      ? ` · ${formatHijriDate(doc.expiryDate)}`
                      : ''}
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
