import { CATEGORY_LABELS, CURRENCIES } from '../data/presets';
import type {
  ComputedDocument,
  CurrencyCode,
  DocumentItem,
  DocumentStatus,
  RecurrenceCycle,
} from '../types/document';

export const HIJRI_MONTHS = [
  { value: 1, name: 'محرم' },
  { value: 2, name: 'صفر' },
  { value: 3, name: 'ربيع الأول' },
  { value: 4, name: 'ربيع الآخر' },
  { value: 5, name: 'جمادى الأولى' },
  { value: 6, name: 'جمادى الآخرة' },
  { value: 7, name: 'رجب' },
  { value: 8, name: 'شعبان' },
  { value: 9, name: 'رمضان' },
  { value: 10, name: 'شوال' },
  { value: 11, name: 'ذو القعدة' },
  { value: 12, name: 'ذو الحجة' },
];

export const GREGORIAN_WEEKDAYS = [
  'الأحد',
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
];

export function getTodayISO(): string {
  const now = new Date();
  const y = now.getFullYear();
  const m = String(now.getMonth() + 1).padStart(2, '0');
  const d = String(now.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function parseISODate(iso: string): Date {
  if (typeof iso !== 'string' || !iso.includes('-')) {
    const now = new Date();
    return new Date(now.getFullYear(), now.getMonth(), now.getDate(), 12, 0, 0, 0);
  }
  const [y, m, d] = iso.split('-').map(Number);
  return new Date(y || 2025, (m || 1) - 1, d || 1, 12, 0, 0, 0);
}

export function formatDateToISO(date: Date): string {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, '0');
  const d = String(date.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function getDaysRemaining(expiryDate: string): number {
  const today = parseISODate(getTodayISO());
  const expiry = parseISODate(expiryDate);
  const diffMs = expiry.getTime() - today.getTime();
  return Math.round(diffMs / 86_400_000);
}

export function computeDocumentStatus(
  daysRemaining: number,
  reminderDays: number,
  urgentThresholdDays: number
): DocumentStatus {
  if (daysRemaining < 0) return 'expired';
  if (daysRemaining <= urgentThresholdDays) return 'urgent';
  if (daysRemaining <= Math.max(reminderDays, urgentThresholdDays)) return 'warning';
  return 'safe';
}

export function computeDocument(
  doc: DocumentItem,
  urgentThresholdDays: number
): ComputedDocument {
  const daysRemaining = getDaysRemaining(doc.expiryDate);
  const status = computeDocumentStatus(
    daysRemaining,
    doc.reminderDays,
    urgentThresholdDays
  );
  return {
    ...doc,
    daysRemaining,
    status,
  };
}

export function formatGregorianDate(iso: string): string {
  if (!iso) return '—';
  const date = parseISODate(iso);
  return new Intl.DateTimeFormat('ar-SA-u-nu-latn', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
  }).format(date);
}

export function formatHijriDate(iso: string): string {
  if (!iso) return '';
  try {
    const date = parseISODate(iso);
    return new Intl.DateTimeFormat('ar-SA-u-ca-islamic-umalqura-nu-latn', {
      day: 'numeric',
      month: 'short',
      year: 'numeric',
    }).format(date);
  } catch {
    return '';
  }
}

export interface HijriParts {
  year: number;
  month: number;
  day: number;
  monthName: string;
}

export function getHijriParts(isoOrDate: string | Date): HijriParts {
  const date = typeof isoOrDate === 'string' ? parseISODate(isoOrDate) : isoOrDate;
  try {
    const numericFmt = new Intl.DateTimeFormat(
      'en-US-u-ca-islamic-umalqura-nu-latn',
      {
        year: 'numeric',
        month: 'numeric',
        day: 'numeric',
      }
    );
    const parts = numericFmt.formatToParts(date);
    const year = Number(parts.find((p) => p.type === 'year')?.value ?? 1447);
    const month = Number(parts.find((p) => p.type === 'month')?.value ?? 1);
    const day = Number(parts.find((p) => p.type === 'day')?.value ?? 1);
    const monthName =
      HIJRI_MONTHS.find((m) => m.value === month)?.name ?? String(month);
    return { year, month, day, monthName };
  } catch {
    return { year: 1447, month: 1, day: 1, monthName: 'محرم' };
  }
}

function compareHijri(
  a: { year: number; month: number; day: number },
  b: { year: number; month: number; day: number }
): number {
  if (a.year !== b.year) return a.year - b.year;
  if (a.month !== b.month) return a.month - b.month;
  return a.day - b.day;
}

export function hijriToGregorianISO(
  hYear: number,
  hMonth: number,
  hDay: number
): string | null {
  if (
    !Number.isFinite(hYear) ||
    !Number.isFinite(hMonth) ||
    !Number.isFinite(hDay) ||
    hYear < 1356 ||
    hYear > 1520 ||
    hMonth < 1 ||
    hMonth > 12 ||
    hDay < 1 ||
    hDay > 30
  ) {
    return null;
  }

  // Approximate Gregorian date for binary search window
  const approxGregYear = Math.floor(hYear * 0.970229 + 621.5643);
  const center = new Date(approxGregYear, 0, 1, 12, 0, 0, 0);
  let low = new Date(center.getTime() - 400 * 86_400_000).getTime();
  let high = new Date(center.getTime() + 800 * 86_400_000).getTime();

  const target = { year: hYear, month: hMonth, day: hDay };
  let bestMatch: Date | null = null;

  while (low <= high) {
    const mid = Math.floor((low + high) / 2);
    const candidate = new Date(mid);
    candidate.setHours(12, 0, 0, 0);
    const parts = getHijriParts(candidate);
    const cmp = compareHijri(parts, target);
    if (cmp === 0) {
      bestMatch = candidate;
      break;
    }
    if (cmp < 0) {
      low = mid + 86_400_000;
    } else {
      high = mid - 86_400_000;
    }
  }

  // Handle 29-day Hijri months when user picks day 30
  if (!bestMatch && hDay === 30) {
    return hijriToGregorianISO(hYear, hMonth, 29);
  }

  return bestMatch ? formatDateToISO(bestMatch) : null;
}

export function formatHijriMonthSpan(year: number, monthIndex: number): string {
  const firstDay = new Date(year, monthIndex, 1, 12, 0, 0, 0);
  const lastDay = new Date(year, monthIndex + 1, 0, 12, 0, 0, 0);
  const start = getHijriParts(firstDay);
  const end = getHijriParts(lastDay);

  if (start.year === end.year && start.month === end.month) {
    return `${start.monthName} ${start.year} هـ`;
  }
  if (start.year === end.year) {
    return `${start.monthName} — ${end.monthName} ${start.year} هـ`;
  }
  return `${start.monthName} ${start.year} — ${end.monthName} ${end.year} هـ`;
}

export function formatDaysRemainingLabel(days: number): string {
  if (days < -1) return `منتهية منذ ${Math.abs(days)} يومًا`;
  if (days === -1) return 'منتهية منذ أمس';
  if (days === 0) return 'تنتهي اليوم';
  if (days === 1) return 'تنتهي غدًا';
  if (days === 2) return 'بعد يومين';
  if (days <= 10) return `بعد ${days} أيام`;
  return `بعد ${days} يومًا`;
}

export function formatCurrency(amount: number, currency: CurrencyCode): string {
  const meta = CURRENCIES[currency] ?? CURRENCIES.SAR;
  const formatted = new Intl.NumberFormat('en-US', {
    maximumFractionDigits: 0,
  }).format(Math.round(amount || 0));
  return `${formatted} ${meta.symbol}`;
}

export function addRecurrenceToDate(
  iso: string,
  recurrence: RecurrenceCycle
): string {
  const date = parseISODate(iso);
  switch (recurrence) {
    case 'daily':
      date.setDate(date.getDate() + 1);
      break;
    case 'weekly':
      date.setDate(date.getDate() + 7);
      break;
    case 'monthly':
      date.setMonth(date.getMonth() + 1);
      break;
    case 'quarterly':
      date.setMonth(date.getMonth() + 3);
      break;
    case 'semiannual':
      date.setMonth(date.getMonth() + 6);
      break;
    case 'yearly':
      date.setFullYear(date.getFullYear() + 1);
      break;
    case 'two_years':
      date.setFullYear(date.getFullYear() + 2);
      break;
    case 'five_years':
      date.setFullYear(date.getFullYear() + 5);
      break;
    case 'ten_years':
      date.setFullYear(date.getFullYear() + 10);
      break;
    case 'none':
    default:
      date.setFullYear(date.getFullYear() + 1);
      break;
  }
  return formatDateToISO(date);
}

export function isPassportDocument(doc: Pick<DocumentItem, 'title' | 'category'>): boolean {
  const title = doc.title.toLowerCase();
  return (
    title.includes('جواز') ||
    title.includes('passport') ||
    (doc.category === 'identity' && title.includes('سفر'))
  );
}

export function maskDocumentNumber(docNumber?: string, masked = true): string {
  if (!docNumber) return '—';
  const clean = docNumber.trim();
  if (!masked || clean.length <= 4) return clean;
  const visible = clean.slice(-4);
  const stars = '•'.repeat(Math.min(6, Math.max(3, clean.length - 4)));
  return `${stars}${visible}`;
}

export interface MonthlyForecastBucket {
  key: string; // YYYY-MM
  year: number;
  monthIndex: number;
  label: string;
  shortLabel: string;
  totalCost: number;
  count: number;
  items: {
    docId: string;
    title: string;
    holder: string;
    category: DocumentItem['category'];
    dueDate: string;
    cost: number;
  }[];
}

export function build12MonthForecast(
  documents: ComputedDocument[],
  monthsCount = 12
): MonthlyForecastBucket[] {
  const now = new Date();
  now.setHours(12, 0, 0, 0);
  const startYear = now.getFullYear();
  const startMonth = now.getMonth();

  const buckets: MonthlyForecastBucket[] = [];
  const bucketMap = new Map<string, MonthlyForecastBucket>();

  for (let i = 0; i < monthsCount; i++) {
    const d = new Date(startYear, startMonth + i, 1, 12, 0, 0, 0);
    const key = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
    const label = new Intl.DateTimeFormat('ar-SA-u-nu-latn', {
      month: 'long',
      year: 'numeric',
    }).format(d);
    const shortLabel = new Intl.DateTimeFormat('ar-SA-u-nu-latn', {
      month: 'short',
    }).format(d);

    const bucket: MonthlyForecastBucket = {
      key,
      year: d.getFullYear(),
      monthIndex: d.getMonth(),
      label,
      shortLabel,
      totalCost: 0,
      count: 0,
      items: [],
    };
    buckets.push(bucket);
    bucketMap.set(key, bucket);
  }

  const rangeStart = new Date(startYear, startMonth, 1, 12, 0, 0, 0);
  const rangeEnd = new Date(startYear, startMonth + monthsCount, 0, 12, 0, 0, 0);

  for (const doc of documents) {
    let cursorISO = doc.expiryDate;
    let cursorDate = parseISODate(cursorISO);

    // If expired already, project into the current month for immediate catch-up
    if (cursorDate < rangeStart) {
      if (doc.recurrence === 'none') {
        const firstBucket = buckets[0];
        if (firstBucket) {
          firstBucket.totalCost += doc.estimatedCost || 0;
          firstBucket.count += 1;
          firstBucket.items.push({
            docId: doc.id,
            title: doc.title,
            holder: doc.holder,
            category: doc.category,
            dueDate: doc.expiryDate,
            cost: doc.estimatedCost || 0,
          });
        }
        continue;
      }
      // Also include the overdue renewal in current month
      const firstBucket = buckets[0];
      if (firstBucket) {
        firstBucket.totalCost += doc.estimatedCost || 0;
        firstBucket.count += 1;
        firstBucket.items.push({
          docId: doc.id,
          title: doc.title,
          holder: doc.holder,
          category: doc.category,
          dueDate: doc.expiryDate,
          cost: doc.estimatedCost || 0,
        });
      }
      let safety = 0;
      while (cursorDate <= rangeStart && safety < 24) {
        cursorISO = addRecurrenceToDate(cursorISO, doc.recurrence);
        cursorDate = parseISODate(cursorISO);
        safety++;
      }
    }

    let iterations = 0;
    while (cursorDate <= rangeEnd && iterations < 14) {
      if (cursorDate >= rangeStart) {
        const key = `${cursorDate.getFullYear()}-${String(
          cursorDate.getMonth() + 1
        ).padStart(2, '0')}`;
        const bucket = bucketMap.get(key);
        if (bucket) {
          bucket.totalCost += doc.estimatedCost || 0;
          bucket.count += 1;
          bucket.items.push({
            docId: doc.id,
            title: doc.title,
            holder: doc.holder,
            category: doc.category,
            dueDate: cursorISO,
            cost: doc.estimatedCost || 0,
          });
        }
      }
      if (
        doc.recurrence === 'none' ||
        ((doc.recurrence === 'daily' || doc.recurrence === 'weekly') &&
          (doc.estimatedCost || 0) <= 0)
      ) {
        break;
      }
      cursorISO = addRecurrenceToDate(cursorISO, doc.recurrence);
      cursorDate = parseISODate(cursorISO);
      iterations++;
    }
  }

  return buckets;
}

export interface CalendarCell {
  iso: string;
  dayNumber: number;
  inCurrentMonth: boolean;
  isToday: boolean;
  hijriDay: number;
  hijriMonthName: string;
  documents: ComputedDocument[];
}

export function buildCalendarMonthGrid(
  year: number,
  monthIndex: number,
  documents: ComputedDocument[]
): CalendarCell[] {
  const firstOfMonth = new Date(year, monthIndex, 1, 12, 0, 0, 0);
  const startWeekday = firstOfMonth.getDay(); // 0 = Sun ... 6 = Sat
  const startDate = new Date(year, monthIndex, 1 - startWeekday, 12, 0, 0, 0);
  const todayISO = getTodayISO();

  const docsByDate = new Map<string, ComputedDocument[]>();
  for (const doc of documents) {
    const existing = docsByDate.get(doc.expiryDate) ?? [];
    existing.push(doc);
    docsByDate.set(doc.expiryDate, existing);
  }

  const cells: CalendarCell[] = [];
  for (let i = 0; i < 42; i++) {
    const cellDate = new Date(startDate.getTime() + i * 86_400_000);
    const iso = formatDateToISO(cellDate);
    const hijri = getHijriParts(cellDate);
    cells.push({
      iso,
      dayNumber: cellDate.getDate(),
      inCurrentMonth: cellDate.getMonth() === monthIndex,
      isToday: iso === todayISO,
      hijriDay: hijri.day,
      hijriMonthName: hijri.monthName,
      documents: docsByDate.get(iso) ?? [],
    });
  }
  return cells;
}

export interface ICSExportOptions {
  includeSameDayAlarm?: boolean;
  extraReminderDays?: number[];
  includeHijriInDescription?: boolean;
  calendarName?: string;
}

function escapeICSText(text: string): string {
  return text
    .replace(/\\/g, '\\\\')
    .replace(/\n/g, '\\n')
    .replace(/,/g, '\\,')
    .replace(/;/g, '\\;');
}

function mapRecurrenceToRRule(recurrence: ComputedDocument['recurrence']): string | null {
  switch (recurrence) {
    case 'daily':
      return 'FREQ=DAILY';
    case 'weekly':
      return 'FREQ=WEEKLY';
    case 'monthly':
      return 'FREQ=MONTHLY';
    case 'quarterly':
      return 'FREQ=MONTHLY;INTERVAL=3';
    case 'semiannual':
      return 'FREQ=MONTHLY;INTERVAL=6';
    case 'yearly':
      return 'FREQ=YEARLY';
    case 'two_years':
      return 'FREQ=YEARLY;INTERVAL=2';
    case 'five_years':
      return 'FREQ=YEARLY;INTERVAL=5';
    case 'ten_years':
      return 'FREQ=YEARLY;INTERVAL=10';
    default:
      return null;
  }
}

export function buildGoogleCalendarEventUrl(
  doc: ComputedDocument,
  currency: CurrencyCode,
  includeHijri = true
): string {
  const timeStr =
    doc.reminderTime && /^\d{2}:\d{2}$/.test(doc.reminderTime)
      ? doc.reminderTime
      : '09:00';
  const [hh, mm] = timeStr.split(':').map(Number);
  const baseDate = parseISODate(doc.expiryDate);
  const start = new Date(
    baseDate.getFullYear(),
    baseDate.getMonth(),
    baseDate.getDate(),
    Number.isFinite(hh) ? hh : 9,
    Number.isFinite(mm) ? mm : 0
  );
  const end = new Date(start.getTime() + 30 * 60 * 1000);
  const fmt = (d: Date) =>
    `${d.getFullYear()}${String(d.getMonth() + 1).padStart(2, '0')}${String(
      d.getDate()
    ).padStart(2, '0')}T${String(d.getHours()).padStart(2, '0')}${String(
      d.getMinutes()
    ).padStart(2, '0')}00`;

  const details: string[] = [
    `الفئة: ${doc.customCategoryLabel?.trim() || CATEGORY_LABELS[doc.category]}`,
    `المالك: ${doc.holder}`,
  ];
  if (includeHijri) {
    details.push(`التاريخ الهجري: ${formatHijriDate(doc.expiryDate)}`);
  }
  if (doc.estimatedCost > 0) {
    details.push(`التكلفة التقديرية: ${formatCurrency(doc.estimatedCost, currency)}`);
  }
  if (doc.notes) details.push(`ملاحظات: ${doc.notes}`);

  const params = new URLSearchParams({
    action: 'TEMPLATE',
    text: `${doc.title} (${doc.holder})`,
    dates: `${fmt(start)}/${fmt(end)}`,
    details: details.join('\n'),
  });
  const rrule = mapRecurrenceToRRule(doc.recurrence);
  if (rrule) {
    params.set('recur', `RRULE:${rrule}`);
  }
  return `https://calendar.google.com/calendar/render?${params.toString()}`;
}

export function generateICSContent(
  documents: ComputedDocument[],
  currency: CurrencyCode,
  options: ICSExportOptions = {}
): string {
  const {
    includeSameDayAlarm = true,
    extraReminderDays = [7, 1],
    includeHijriInDescription = true,
    calendarName = 'تذكيرات وثائقي',
  } = options;

  const lines: string[] = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Wathaiqi//Document Tracker//AR',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    `X-WR-CALNAME:${escapeICSText(calendarName)}`,
  ];

  const dtStamp = new Date().toISOString().replace(/[-:]/g, '').split('.')[0] + 'Z';

  for (const doc of documents) {
    const timeStr =
      doc.reminderTime && /^\d{2}:\d{2}$/.test(doc.reminderTime)
        ? doc.reminderTime
        : '09:00';
    const [hh, mm] = timeStr.split(':').map(Number);
    const baseDate = parseISODate(doc.expiryDate);
    const start = new Date(
      baseDate.getFullYear(),
      baseDate.getMonth(),
      baseDate.getDate(),
      Number.isFinite(hh) ? hh : 9,
      Number.isFinite(mm) ? mm : 0
    );
    const end = new Date(start.getTime() + 30 * 60 * 1000);
    const fmtDateTime = (d: Date) =>
      `${d.getFullYear()}${String(d.getMonth() + 1).padStart(2, '0')}${String(
        d.getDate()
      ).padStart(2, '0')}T${String(d.getHours()).padStart(2, '0')}${String(
        d.getMinutes()
      ).padStart(2, '0')}00`;

    const dtStart = fmtDateTime(start);
    const dtEnd = fmtDateTime(end);

    const descParts = [
      `الفئة: ${doc.customCategoryLabel?.trim() || CATEGORY_LABELS[doc.category]}`,
      `المالك: ${doc.holder}`,
    ];
    if (doc.documentNumber) descParts.push(`الرقم المرجعي: ${doc.documentNumber}`);
    if (doc.issuer) descParts.push(`الجهة المصدرة: ${doc.issuer}`);
    if (includeHijriInDescription) {
      descParts.push(`التاريخ الهجري: ${formatHijriDate(doc.expiryDate)}`);
    }
    if (doc.estimatedCost > 0) {
      descParts.push(`التكلفة التقديرية: ${formatCurrency(doc.estimatedCost, currency)}`);
    }
    if (doc.latePenalty && doc.latePenalty > 0) {
      descParts.push(`غرامة التأخير المتوقعة: ${formatCurrency(doc.latePenalty, currency)}`);
    }
    if (doc.renewalUrl) descParts.push(`رابط التجديد: ${doc.renewalUrl}`);
    if (doc.notes) descParts.push(`ملاحظات: ${doc.notes}`);

    const alarmDays = new Set<number>();
    if (doc.reminderDays > 0) alarmDays.add(doc.reminderDays);
    for (const extra of extraReminderDays) {
      if (extra > 0) alarmDays.add(extra);
    }

    const rrule = mapRecurrenceToRRule(doc.recurrence);

    lines.push('BEGIN:VEVENT');
    lines.push(`UID:wathaiqi-${doc.id}@wathaiqi.local`);
    lines.push(`DTSTAMP:${dtStamp}`);
    lines.push(`DTSTART:${dtStart}`);
    lines.push(`DTEND:${dtEnd}`);
    if (rrule) lines.push(`RRULE:${rrule}`);
    lines.push(`SUMMARY:${escapeICSText(`${doc.title} (${doc.holder})`)}`);
    lines.push(`DESCRIPTION:${escapeICSText(descParts.join('\n'))}`);

    for (const d of Array.from(alarmDays).sort((a, b) => b - a)) {
      lines.push('BEGIN:VALARM');
      lines.push('ACTION:DISPLAY');
      lines.push(`TRIGGER:-P${d}D`);
      lines.push(
        `DESCRIPTION:${escapeICSText(`تذكير قبل ${d} يومًا: ${doc.title}`)}`
      );
      lines.push('END:VALARM');
    }

    if (includeSameDayAlarm) {
      lines.push('BEGIN:VALARM');
      lines.push('ACTION:DISPLAY');
      lines.push('TRIGGER:PT0M');
      lines.push(`DESCRIPTION:${escapeICSText(`حان موعد: ${doc.title}`)}`);
      lines.push('END:VALARM');
    }

    lines.push('END:VEVENT');
  }

  lines.push('END:VCALENDAR');
  return lines.join('\r\n');
}

export function downloadTextFile(
  filename: string,
  content: string,
  mimeType = 'text/plain;charset=utf-8'
): void {
  const blob = new Blob([content], { type: mimeType });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  document.body.appendChild(link);
  link.click();
  document.body.removeChild(link);
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export function buildPlainTextSummary(
  documents: ComputedDocument[],
  currency: CurrencyCode,
  showHijri = true
): string {
  const urgent = documents
    .filter((d) => d.status === 'expired' || d.status === 'urgent' || d.status === 'warning')
    .sort((a, b) => a.daysRemaining - b.daysRemaining);

  if (urgent.length === 0) {
    return 'ملخص وثائقي: جميع الوثائق والالتزامات سارية ولا توجد استحقاقات قريبة.';
  }

  const lines = ['ملخص الوثائق المستحقة — وثائقي:', ''];
  for (const doc of urgent) {
    const hijriPart = showHijri ? ` (${formatHijriDate(doc.expiryDate)})` : '';
    const costPart =
      doc.estimatedCost > 0
        ? ` · التكلفة: ${formatCurrency(doc.estimatedCost, currency)}`
        : '';
    lines.push(
      `• ${doc.title} (${doc.holder}) — ${formatDaysRemainingLabel(doc.daysRemaining)} — ${formatGregorianDate(doc.expiryDate)}${hijriPart}${costPart}`
    );
  }
  return lines.join('\n');
}

export function buildWhatsAppReminderText(
  doc: ComputedDocument,
  currency: CurrencyCode,
  showHijri = true
): string {
  const parts = [
    `تذكير تجديد وثيقة — وثائقي`,
    `الوثيقة: ${doc.title} (${doc.holder})`,
    `الحالة: ${formatDaysRemainingLabel(doc.daysRemaining)}`,
    `تاريخ الانتهاء: ${formatGregorianDate(doc.expiryDate)}${showHijri ? ` (${formatHijriDate(doc.expiryDate)})` : ''}`,
  ];
  if (doc.documentNumber) parts.push(`الرقم المرجعي: ${doc.documentNumber}`);
  if (doc.issuer) parts.push(`الجهة: ${doc.issuer}`);
  if (doc.estimatedCost > 0) {
    parts.push(`التكلفة التقديرية: ${formatCurrency(doc.estimatedCost, currency)}`);
  }
  if (doc.latePenalty && doc.latePenalty > 0) {
    parts.push(`غرامة التأخير المتوقعة: ${formatCurrency(doc.latePenalty, currency)}`);
  }
  if (doc.renewalUrl) {
    parts.push(`بوابة التجديد: ${doc.renewalUrl}`);
  }
  return parts.join('\n');
}

export function buildWhatsAppReminderUrl(
  doc: ComputedDocument,
  currency: CurrencyCode,
  showHijri = true
): string {
  const text = buildWhatsAppReminderText(doc, currency, showHijri);
  return `https://wa.me/?text=${encodeURIComponent(text)}`;
}
