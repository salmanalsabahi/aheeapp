import React, { useMemo, useRef, useState } from 'react';
import {
  Camera,
  Loader2,
  Paperclip,
  Plus,
  Sparkles,
  Trash2,
  X,
} from 'lucide-react';
import { CATEGORY_LABELS, RECURRENCE_LABELS } from '../data/presets';
import type {
  AppSettings,
  ChecklistItem,
  DocumentAttachment,
  DocumentCategory,
  DocumentItem,
  RecurrenceCycle,
} from '../types/document';
import {
  formatGregorianDate,
  formatHijriDate,
  getHijriParts,
  getTodayISO,
  HIJRI_MONTHS,
  hijriToGregorianISO,
} from '../utils/dates';
import { compressImageFile, sanitizeExternalUrl } from '../utils/security';

interface DocumentFormModalProps {
  initialDoc?: DocumentItem | null;
  settings: AppSettings;
  existingHolders: string[];
  onClose: () => void;
  onSave: (
    payload: Omit<DocumentItem, 'id' | 'createdAt' | 'updatedAt' | 'history'>,
    editId?: string
  ) => void;
  onToast: (message: string) => void;
}

export const DocumentFormModal: React.FC<DocumentFormModalProps> = ({
  initialDoc,
  settings,
  existingHolders,
  onClose,
  onSave,
  onToast,
}) => {
  const isEditing = Boolean(initialDoc);
  const scanFileRef = useRef<HTMLInputElement | null>(null);
  const attachFileRef = useRef<HTMLInputElement | null>(null);

  const defaultExpiry = initialDoc?.expiryDate || getTodayISO();
  const initialHijri = getHijriParts(defaultExpiry);

  const [title, setTitle] = useState(initialDoc?.title ?? '');
  const [category, setCategory] = useState<DocumentCategory>(
    initialDoc?.category ?? 'identity'
  );
  const [customCategoryLabel, setCustomCategoryLabel] = useState(
    initialDoc?.customCategoryLabel ?? ''
  );
  const [holder, setHolder] = useState(initialDoc?.holder ?? 'شخصي');
  const [issuer, setIssuer] = useState(initialDoc?.issuer ?? '');
  const [documentNumber, setDocumentNumber] = useState(
    initialDoc?.documentNumber ?? ''
  );
  const [expiryDate, setExpiryDate] = useState(defaultExpiry);
  const [reminderTime, setReminderTime] = useState(
    initialDoc?.reminderTime ?? '09:00'
  );
  const [dateInputMode, setDateInputMode] = useState<'gregorian' | 'hijri'>(
    'gregorian'
  );
  const [hYear, setHYear] = useState(initialHijri.year);
  const [hMonth, setHMonth] = useState(initialHijri.month);
  const [hDay, setHDay] = useState(initialHijri.day);

  const [reminderDays, setReminderDays] = useState(
    initialDoc?.reminderDays ?? settings.defaultReminderDays
  );
  const [estimatedCost, setEstimatedCost] = useState(
    initialDoc?.estimatedCost ?? 0
  );
  const [latePenalty, setLatePenalty] = useState(initialDoc?.latePenalty ?? 0);
  const [renewalUrl, setRenewalUrl] = useState(initialDoc?.renewalUrl ?? '');
  const [recurrence, setRecurrence] = useState<RecurrenceCycle>(
    initialDoc?.recurrence ?? 'yearly'
  );
  const [notes, setNotes] = useState(initialDoc?.notes ?? '');
  const [attachment, setAttachment] = useState<DocumentAttachment | undefined>(
    initialDoc?.attachment
  );
  const [checklist, setChecklist] = useState<ChecklistItem[]>(
    () => initialDoc?.checklist ?? []
  );
  const [newTask, setNewTask] = useState('');

  const [quickSentence, setQuickSentence] = useState('');
  const [parsingSentence, setParsingSentence] = useState(false);
  const [scanning, setScanning] = useState(false);
  const [scanError, setScanError] = useState('');
  const [formError, setFormError] = useState('');

  const holderSuggestions = useMemo(() => {
    const base = new Set(['شخصي', 'العائلة', 'المركبة', 'السكن', 'العمل']);
    for (const h of existingHolders) base.add(h);
    return Array.from(base);
  }, [existingHolders]);

  const syncGregorianToHijri = (iso: string) => {
    setExpiryDate(iso);
    if (/^\d{4}-\d{2}-\d{2}$/.test(iso)) {
      const hp = getHijriParts(iso);
      setHYear(hp.year);
      setHMonth(hp.month);
      setHDay(hp.day);
    }
  };

  const syncHijriToGregorian = (y: number, m: number, d: number) => {
    setHYear(y);
    setHMonth(m);
    setHDay(d);
    const converted = hijriToGregorianISO(y, m, d);
    if (converted) {
      setExpiryDate(converted);
    }
  };

  const handleAIScan = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setScanError('');
    setScanning(true);
    try {
      const compressed = await compressImageFile(file, 1400, 0.82);
      setAttachment(compressed);

      const response = await fetch('/api/scan-document', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          imageBase64: compressed.dataUrl,
          mimeType: compressed.mimeType,
        }),
      });

      const data = await response.json();
      if (!response.ok) {
        throw new Error(data?.error || 'تعذر قراءة الصورة.');
      }

      if (data.title) setTitle(data.title);
      if (data.category) setCategory(data.category);
      if (data.holder) setHolder(data.holder);
      if (data.issuer) setIssuer(data.issuer);
      if (data.documentNumber) setDocumentNumber(data.documentNumber);
      if (data.expiryDate) syncGregorianToHijri(data.expiryDate);
      if (data.reminderTime) setReminderTime(data.reminderTime);
      if (typeof data.estimatedCost === 'number') {
        setEstimatedCost(data.estimatedCost);
      }
      if (data.recurrence) setRecurrence(data.recurrence);
      if (typeof data.reminderDays === 'number') {
        setReminderDays(data.reminderDays);
      }
      if (data.notes) setNotes(data.notes);
      if (Array.isArray(data.checklist) && data.checklist.length > 0) {
        setChecklist(
          data.checklist.map((label: string, idx: number) => ({
            id: `ai-${idx}-${Date.now()}`,
            label,
            done: false,
          }))
        );
      }
      onToast('تم استخراج بيانات الوثيقة وإرفاق الصورة بنجاح.');
    } catch (err) {
      setScanError(
        err instanceof Error
          ? err.message
          : 'تعذر تحليل الصورة. يمكنك تعبئة الحقول يدويًا.'
      );
    } finally {
      setScanning(false);
      e.target.value = '';
    }
  };

  const handleQuickParse = async () => {
    const clean = quickSentence.trim();
    if (!clean || parsingSentence) return;
    setScanError('');
    setParsingSentence(true);
    try {
      const response = await fetch('/api/parse-reminder', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          text: clean,
          todayIso: getTodayISO(),
        }),
      });
      const data = await response.json();
      if (!response.ok) {
        throw new Error(data?.error || 'تعذر تحويل الجملة.');
      }

      if (data.title) setTitle(data.title);
      if (data.category) setCategory(data.category);
      if (data.holder) setHolder(data.holder);
      if (data.issuer) setIssuer(data.issuer);
      if (data.documentNumber) setDocumentNumber(data.documentNumber);
      if (data.expiryDate) syncGregorianToHijri(data.expiryDate);
      if (data.reminderTime) setReminderTime(data.reminderTime);
      if (typeof data.estimatedCost === 'number') {
        setEstimatedCost(data.estimatedCost);
      }
      if (data.recurrence) setRecurrence(data.recurrence);
      if (typeof data.reminderDays === 'number') {
        setReminderDays(data.reminderDays);
      }
      if (data.notes) setNotes(data.notes);
      if (Array.isArray(data.checklist) && data.checklist.length > 0) {
        setChecklist(
          data.checklist.map((label: string, idx: number) => ({
            id: `ai-txt-${idx}-${Date.now()}`,
            label,
            done: false,
          }))
        );
      }
      onToast('تمت تعبئة الحقول تلقائياً من جملتك.');
    } catch (err) {
      setScanError(
        err instanceof Error
          ? err.message
          : 'تعذر تحليل الجملة. يمكنك تعبئة الحقول يدوياً.'
      );
    } finally {
      setParsingSentence(false);
    }
  };

  const handleLocalAttach = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const compressed = await compressImageFile(file);
      setAttachment(compressed);
      onToast('تم حفظ نسخة الصورة مضغوطة محليًا.');
    } catch (err) {
      setFormError(
        err instanceof Error ? err.message : 'تعذر إرفاق الصورة المختارة.'
      );
    } finally {
      e.target.value = '';
    }
  };

  const handleAddChecklistTask = () => {
    const clean = newTask.trim();
    if (!clean) return;
    setChecklist((prev) => [
      ...prev,
      { id: `chk-${Date.now()}-${prev.length}`, label: clean, done: false },
    ]);
    setNewTask('');
  };

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    setFormError('');

    if (!title.trim()) {
      setFormError('يرجى إدخال اسم الوثيقة أو الالتزام.');
      return;
    }
    if (!/^\d{4}-\d{2}-\d{2}$/.test(expiryDate)) {
      setFormError('يرجى تحديد تاريخ انتهاء صالح.');
      return;
    }
    const cleanUrl = renewalUrl.trim();
    if (cleanUrl && !sanitizeExternalUrl(cleanUrl)) {
      setFormError('رابط بوابة التجديد غير صالح. يرجى استخدام رابط http/https.');
      return;
    }

    onSave(
      {
        title: title.trim(),
        category,
        customCategoryLabel:
          category === 'custom' && customCategoryLabel.trim()
            ? customCategoryLabel.trim()
            : undefined,
        holder: holder.trim() || 'شخصي',
        issuer: issuer.trim() || undefined,
        documentNumber: documentNumber.trim() || undefined,
        expiryDate,
        reminderTime: reminderTime.trim() || '09:00',
        reminderDays: Math.max(0, Number(reminderDays) ?? 30),
        estimatedCost: Math.max(0, Number(estimatedCost) || 0),
        latePenalty: Math.max(0, Number(latePenalty) || 0),
        renewalUrl: cleanUrl ? sanitizeExternalUrl(cleanUrl) ?? undefined : undefined,
        recurrence,
        notes: notes.trim() || undefined,
        attachment,
        checklist,
      },
      initialDoc?.id
    );
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-3 backdrop-blur-xs sm:p-5">
      <div className="flex max-h-[92vh] w-full max-w-2xl flex-col overflow-hidden rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] shadow-xl">
        {/* Header */}
        <div className="flex items-center justify-between border-b border-[var(--border-subtle)] px-5 py-4">
          <div>
            <h2 className="text-base font-bold text-[var(--text-primary)]">
              {isEditing
                ? 'تعديل بيانات التذكير أو الوثيقة'
                : 'إضافة تذكير عام (وثيقة، موعد، علاج، فاتورة...)'}
            </h2>
            <p className="text-xs text-[var(--text-muted)]">
              يمكنك إضافة أي شيء تريد تذكيرك به: وثيقة رسمية، موعد طبي، جرعة علاج، أو التزام مالي.
            </p>
          </div>
          <button
            type="button"
            onClick={onClose}
            className="inline-flex h-8 w-8 items-center justify-center rounded-lg text-[var(--text-muted)] hover:bg-[var(--bg-subtle)] hover:text-[var(--text-primary)]"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        {/* Scrollable Body */}
        <form onSubmit={handleSubmit} className="flex-1 overflow-y-auto p-5">
          <div className="space-y-5">
            {/* AI Scanner & Quick Natural Language Box */}
            <div className="space-y-3 rounded-xl border border-[var(--border-subtle)] bg-[var(--accent-primary-soft)] p-4">
              <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
                <div className="flex items-start gap-2.5">
                  <Sparkles className="mt-0.5 h-4 w-4 shrink-0 text-[var(--accent-primary)]" />
                  <div>
                    <p className="text-xs font-bold text-[var(--text-primary)]">
                      القراءة الذكية من الصورة أو جملة سريعة (AI)
                    </p>
                    <p className="mt-0.5 text-[11px] text-[var(--text-secondary)]">
                      امسح صورة الوثيقة/الروشتة أو اكتب جملة مثل «ذكرني بتجديد التأمين بعد شهر بمبلغ 900».
                    </p>
                  </div>
                </div>
                <button
                  type="button"
                  disabled={scanning || parsingSentence}
                  onClick={() => scanFileRef.current?.click()}
                  className="inline-flex shrink-0 items-center justify-center gap-1.5 rounded-lg bg-[var(--accent-primary)] px-3.5 py-2 text-xs font-semibold text-white hover:bg-[var(--accent-primary-hover)] disabled:opacity-60"
                >
                  {scanning ? (
                    <>
                      <Loader2 className="h-3.5 w-3.5 animate-spin" />
                      جارٍ القراءة...
                    </>
                  ) : (
                    <>
                      <Camera className="h-3.5 w-3.5" />
                      مسح صورة
                    </>
                  )}
                </button>
                <input
                  ref={scanFileRef}
                  type="file"
                  accept="image/jpeg,image/png,image/webp"
                  onChange={handleAIScan}
                  className="hidden"
                />
              </div>

              <div className="flex flex-col gap-2 sm:flex-row">
                <input
                  type="text"
                  value={quickSentence}
                  onChange={(e) => setQuickSentence(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter') {
                      e.preventDefault();
                      void handleQuickParse();
                    }
                  }}
                  placeholder="أو اكتب جملة: ذكرني بحبة الضغط يومياً الساعة 8 مساءً..."
                  className="flex-1 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 text-xs text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
                />
                <button
                  type="button"
                  disabled={parsingSentence || scanning || !quickSentence.trim()}
                  onClick={handleQuickParse}
                  className="inline-flex shrink-0 items-center justify-center gap-1.5 rounded-lg border border-[var(--accent-primary)] bg-[var(--bg-surface)] px-3 py-2 text-xs font-semibold text-[var(--accent-primary)] hover:bg-[var(--accent-primary)] hover:text-white disabled:opacity-50"
                >
                  {parsingSentence ? (
                    <>
                      <Loader2 className="h-3.5 w-3.5 animate-spin" />
                      جارٍ التحويل...
                    </>
                  ) : (
                    <>
                      <Sparkles className="h-3.5 w-3.5" />
                      تحويل لتذكير
                    </>
                  )}
                </button>
              </div>

              {scanError && (
                <p className="text-xs font-medium text-[var(--status-danger)]">
                  {scanError}
                </p>
              )}
            </div>

            {/* Primary Fields */}
            <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
              <div className="sm:col-span-2">
                <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                  اسم الوثيقة / الموعد / العلاج / الالتزام *
                </label>
                <input
                  type="text"
                  required
                  value={title}
                  onChange={(e) => setTitle(e.target.value)}
                  placeholder="مثال: علاج الضغط، موعد أسنان، تأمين السيارة، جواز السفر..."
                  className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-sm text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
                />
              </div>

              <div>
                <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                  الفئة / نوع التذكير
                </label>
                <select
                  value={category}
                  onChange={(e) => setCategory(e.target.value as DocumentCategory)}
                  className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-sm text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
                >
                  {(Object.keys(CATEGORY_LABELS) as DocumentCategory[]).map((cat) => (
                    <option key={cat} value={cat}>
                      {CATEGORY_LABELS[cat]}
                    </option>
                  ))}
                </select>
              </div>

              {category === 'custom' && (
                <div>
                  <label className="block text-xs font-semibold text-[var(--accent-primary)]">
                    اسم الفئة المخصصة (اكتب أي تصنيف تريده) *
                  </label>
                  <input
                    type="text"
                    required
                    value={customCategoryLabel}
                    onChange={(e) => setCustomCategoryLabel(e.target.value)}
                    placeholder="مثال: أدوية الوالد، المزرعة، ديون، مناسبات..."
                    className="mt-1.5 w-full rounded-lg border border-[var(--accent-primary)] bg-[var(--bg-subtle)] px-3 py-2 text-sm text-[var(--text-primary)] focus:outline-none"
                  />
                </div>
              )}

              <div>
                <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                  لمن يخص؟ (المالك / الشخص / الملف)
                </label>
                <input
                  type="text"
                  list="holder-suggestions"
                  value={holder}
                  onChange={(e) => setHolder(e.target.value)}
                  placeholder="شخصي، الوالد، العائلة، المركبة، السكن..."
                  className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-sm text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
                />
                <datalist id="holder-suggestions">
                  {holderSuggestions.map((h) => (
                    <option key={h} value={h} />
                  ))}
                </datalist>
              </div>

              <div>
                <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                  الرقم المرجعي / الجرعة / رقم الملف (اختياري)
                </label>
                <input
                  type="text"
                  value={documentNumber}
                  onChange={(e) => setDocumentNumber(e.target.value)}
                  placeholder="مثال: رقم الوثيقة، أو حبة بعد الأكل..."
                  className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-sm text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
                />
              </div>

              <div>
                <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                  الجهة / المستشفى / المكان (اختياري)
                </label>
                <input
                  type="text"
                  value={issuer}
                  onChange={(e) => setIssuer(e.target.value)}
                  placeholder="مثال: مستشفى، عيادة، الجوازات، منصة إيجار..."
                  className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-sm text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
                />
              </div>
            </div>

            {/* Dual Gregorian | Hijri Date Picker + Time of Day */}
            <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-subtle)] p-4">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <label className="text-xs font-bold text-[var(--text-primary)]">
                  تاريخ الموعد / الانتهاء / الاستحقاق *
                </label>
                <div className="inline-flex rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-0.5">
                  <button
                    type="button"
                    onClick={() => setDateInputMode('gregorian')}
                    className={`rounded-md px-2.5 py-1 text-[11px] font-semibold ${
                      dateInputMode === 'gregorian'
                        ? 'bg-[var(--accent-primary)] text-white'
                        : 'text-[var(--text-secondary)]'
                    }`}
                  >
                    ميلادي
                  </button>
                  <button
                    type="button"
                    onClick={() => setDateInputMode('hijri')}
                    className={`rounded-md px-2.5 py-1 text-[11px] font-semibold ${
                      dateInputMode === 'hijri'
                        ? 'bg-[var(--accent-primary)] text-white'
                        : 'text-[var(--text-secondary)]'
                    }`}
                  >
                    هجري (أم القرى)
                  </button>
                </div>
              </div>

              {dateInputMode === 'gregorian' ? (
                <div className="mt-3 grid grid-cols-1 gap-3 sm:grid-cols-3">
                  <div className="sm:col-span-2">
                    <span className="text-[11px] text-[var(--text-muted)]">التاريخ الميلادي</span>
                    <input
                      type="date"
                      required
                      value={expiryDate}
                      onChange={(e) => syncGregorianToHijri(e.target.value)}
                      className="mt-1 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 tabular-nums text-sm text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
                    />
                  </div>
                  <div>
                    <span className="text-[11px] text-[var(--text-muted)]">وقت التذكير (الساعة)</span>
                    <input
                      type="time"
                      value={reminderTime}
                      onChange={(e) => setReminderTime(e.target.value || '09:00')}
                      className="mt-1 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 tabular-nums text-sm text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
                    />
                  </div>
                  <p className="sm:col-span-3 tabular-nums text-xs text-[var(--text-muted)]">
                    الموافق هجريًا:{' '}
                    <strong className="text-[var(--text-primary)]">
                      {formatHijriDate(expiryDate)}
                    </strong>{' '}
                    · الساعة: <strong className="text-[var(--text-primary)]">{reminderTime}</strong>
                  </p>
                </div>
              ) : (
                <div className="mt-3 space-y-2">
                  <div className="grid grid-cols-2 gap-2 sm:grid-cols-4">
                    <div>
                      <span className="text-[11px] text-[var(--text-muted)]">اليوم</span>
                      <select
                        value={hDay}
                        onChange={(e) =>
                          syncHijriToGregorian(hYear, hMonth, Number(e.target.value))
                        }
                        className="mt-1 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-2.5 py-2 tabular-nums text-sm text-[var(--text-primary)]"
                      >
                        {Array.from({ length: 30 }, (_, i) => i + 1).map((d) => (
                          <option key={d} value={d}>
                            {d}
                          </option>
                        ))}
                      </select>
                    </div>
                    <div>
                      <span className="text-[11px] text-[var(--text-muted)]">الشهر</span>
                      <select
                        value={hMonth}
                        onChange={(e) =>
                          syncHijriToGregorian(hYear, Number(e.target.value), hDay)
                        }
                        className="mt-1 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-2.5 py-2 text-sm text-[var(--text-primary)]"
                      >
                        {HIJRI_MONTHS.map((m) => (
                          <option key={m.value} value={m.value}>
                            {m.value} - {m.name}
                          </option>
                        ))}
                      </select>
                    </div>
                    <div>
                      <span className="text-[11px] text-[var(--text-muted)]">السنة هـ</span>
                      <input
                        type="number"
                        min={1400}
                        max={1510}
                        value={hYear}
                        onChange={(e) =>
                          syncHijriToGregorian(
                            Number(e.target.value) || 1447,
                            hMonth,
                            hDay
                          )
                        }
                        className="mt-1 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-2.5 py-2 tabular-nums text-sm text-[var(--text-primary)]"
                      />
                    </div>
                    <div>
                      <span className="text-[11px] text-[var(--text-muted)]">وقت التذكير</span>
                      <input
                        type="time"
                        value={reminderTime}
                        onChange={(e) => setReminderTime(e.target.value || '09:00')}
                        className="mt-1 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-2.5 py-2 tabular-nums text-sm text-[var(--text-primary)]"
                      />
                    </div>
                  </div>
                  <p className="tabular-nums text-xs text-[var(--text-muted)]">
                    الموافق ميلاديًا:{' '}
                    <strong className="text-[var(--text-primary)]">
                      {formatGregorianDate(expiryDate)} ({expiryDate})
                    </strong>{' '}
                    · الساعة: <strong className="text-[var(--text-primary)]">{reminderTime}</strong>
                  </p>
                </div>
              )}
            </div>

            {/* Recurrence, Reminder, Cost, Penalty */}
            <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
              <div className="col-span-2 sm:col-span-2">
                <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                  دورة التكرار / التجديد
                </label>
                <select
                  value={recurrence}
                  onChange={(e) => setRecurrence(e.target.value as RecurrenceCycle)}
                  className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-sm text-[var(--text-primary)]"
                >
                  {(Object.keys(RECURRENCE_LABELS) as RecurrenceCycle[]).map((cycle) => (
                    <option key={cycle} value={cycle}>
                      {RECURRENCE_LABELS[cycle]}
                    </option>
                  ))}
                </select>
              </div>

              <div>
                <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                  تذكير قبل (يوم)
                </label>
                <input
                  type="number"
                  min={0}
                  max={365}
                  value={reminderDays}
                  onChange={(e) => setReminderDays(Math.max(0, Number(e.target.value) || 0))}
                  className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 tabular-nums text-sm text-[var(--text-primary)]"
                />
              </div>

              <div>
                <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                  التكلفة التقديرية (إن وجدت)
                </label>
                <input
                  type="number"
                  min={0}
                  value={estimatedCost}
                  onChange={(e) => setEstimatedCost(Number(e.target.value) || 0)}
                  className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 tabular-nums text-sm text-[var(--text-primary)]"
                />
              </div>

              <div>
                <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                  غرامة التأخير
                </label>
                <input
                  type="number"
                  min={0}
                  value={latePenalty}
                  onChange={(e) => setLatePenalty(Number(e.target.value) || 0)}
                  className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 tabular-nums text-sm text-[var(--text-primary)]"
                />
              </div>

              <div className="col-span-2 sm:col-span-3">
                <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                  رابط بوابة التجديد الرسمية
                </label>
                <input
                  type="url"
                  dir="ltr"
                  value={renewalUrl}
                  onChange={(e) => setRenewalUrl(e.target.value)}
                  placeholder="https://www.absher.sa"
                  className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-left text-sm text-[var(--text-primary)]"
                />
              </div>
            </div>

            {/* Local Compressed Image Attachment */}
            <div>
              <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                صورة مرجعية محفوظة محليًا (اختياري)
              </label>
              <div className="mt-1.5 flex flex-wrap items-center gap-3">
                <button
                  type="button"
                  onClick={() => attachFileRef.current?.click()}
                  className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)]"
                >
                  <Paperclip className="h-3.5 w-3.5" />
                  {attachment ? 'تغيير الصورة المرفقة' : 'إرفاق صورة وثيقة'}
                </button>
                <input
                  ref={attachFileRef}
                  type="file"
                  accept="image/*"
                  onChange={handleLocalAttach}
                  className="hidden"
                />
                {attachment && (
                  <div className="flex items-center gap-2 text-xs text-[var(--text-secondary)]">
                    <img
                      src={attachment.dataUrl}
                      alt="معاينة المرفق"
                      className="h-9 w-9 rounded-md border border-[var(--border-subtle)] object-cover"
                    />
                    <span className="max-w-[160px] truncate">{attachment.name}</span>
                    <button
                      type="button"
                      onClick={() => setAttachment(undefined)}
                      className="text-[var(--status-danger)] hover:underline"
                    >
                      حذف
                    </button>
                  </div>
                )}
              </div>
            </div>

            {/* Checklist Editor */}
            <div>
              <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                خطوات ومستندات التجديد
              </label>
              <div className="mt-1.5 flex gap-2">
                <input
                  type="text"
                  value={newTask}
                  onChange={(e) => setNewTask(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter') {
                      e.preventDefault();
                      handleAddChecklistTask();
                    }
                  }}
                  placeholder="أضف خطوة مثل: سداد الرسوم، الفحص الطبي..."
                  className="flex-1 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-xs text-[var(--text-primary)]"
                />
                <button
                  type="button"
                  onClick={handleAddChecklistTask}
                  className="inline-flex items-center gap-1 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--accent-primary)]"
                >
                  <Plus className="h-3.5 w-3.5" />
                  إضافة
                </button>
              </div>
              {checklist.length > 0 && (
                <ul className="mt-2 space-y-1.5">
                  {checklist.map((item) => (
                    <li
                      key={item.id}
                      className="flex items-center justify-between rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-1.5 text-xs"
                    >
                      <span className="text-[var(--text-primary)]">{item.label}</span>
                      <button
                        type="button"
                        onClick={() =>
                          setChecklist((prev) => prev.filter((c) => c.id !== item.id))
                        }
                        className="text-[var(--text-muted)] hover:text-[var(--status-danger)]"
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                      </button>
                    </li>
                  ))}
                </ul>
              )}
            </div>

            {/* Notes */}
            <div>
              <label className="block text-xs font-semibold text-[var(--text-secondary)]">
                ملاحظات إضافية
              </label>
              <textarea
                rows={2}
                value={notes}
                onChange={(e) => setNotes(e.target.value)}
                placeholder="أي تفاصيل مفيدة عند التجديد..."
                className="mt-1.5 w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-sm text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
              />
            </div>

            {formError && (
              <p className="text-xs font-semibold text-[var(--status-danger)]">
                {formError}
              </p>
            )}
          </div>

          {/* Footer Buttons */}
          <div className="mt-6 flex items-center justify-end gap-2 border-t border-[var(--border-subtle)] pt-4">
            <button
              type="button"
              onClick={onClose}
              className="rounded-lg border border-[var(--border-subtle)] px-4 py-2 text-xs font-semibold text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
            >
              إلغاء
            </button>
            <button
              type="submit"
              className="rounded-lg bg-[var(--accent-primary)] px-5 py-2 text-xs font-semibold text-white hover:bg-[var(--accent-primary-hover)]"
            >
              {isEditing ? 'حفظ التعديلات' : 'حفظ الوثيقة'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
};
