import React, { useRef, useState } from 'react';
import {
  CalendarPlus,
  Check,
  Edit3,
  ExternalLink,
  History,
  MessageCircle,
  Paperclip,
  Plus,
  RefreshCw,
  Trash2,
  X,
} from 'lucide-react';
import { getCategoryDisplayLabel, RECURRENCE_LABELS } from '../data/presets';
import type {
  AppSettings,
  ComputedDocument,
  DocumentAttachment,
} from '../types/document';
import {
  buildWhatsAppReminderUrl,
  downloadTextFile,
  formatCurrency,
  formatDaysRemainingLabel,
  formatGregorianDate,
  formatHijriDate,
  generateICSContent,
} from '../utils/dates';
import {
  compressImageFile,
  isValidImageDataUrl,
  sanitizeExternalUrl,
} from '../utils/security';

interface DocumentDetailDrawerProps {
  doc: ComputedDocument;
  settings: AppSettings;
  onClose: () => void;
  onEdit: (doc: ComputedDocument) => void;
  onRenew: (doc: ComputedDocument) => void;
  onDelete: (id: string) => void;
  onToggleChecklist: (docId: string, itemId: string) => void;
  onAddChecklist: (docId: string, label: string) => void;
  onRemoveChecklist: (docId: string, itemId: string) => void;
  onUpdateAttachment: (docId: string, attachment?: DocumentAttachment) => void;
  onToast: (message: string) => void;
}

export const DocumentDetailDrawer: React.FC<DocumentDetailDrawerProps> = ({
  doc,
  settings,
  onClose,
  onEdit,
  onRenew,
  onDelete,
  onToggleChecklist,
  onAddChecklist,
  onRemoveChecklist,
  onUpdateAttachment,
  onToast,
}) => {
  const [newTask, setNewTask] = useState('');
  const [confirmDelete, setConfirmDelete] = useState(false);
  const [showLightbox, setShowLightbox] = useState(false);
  const attachRef = useRef<HTMLInputElement | null>(null);

  const safeRenewalUrl = sanitizeExternalUrl(doc.renewalUrl);
  const whatsappUrl = buildWhatsAppReminderUrl(
    doc,
    settings.currency,
    settings.showHijriDates
  );

  const handleExportSingleICS = () => {
    const ics = generateICSContent([doc], settings.currency, {
      includeHijriInDescription: settings.showHijriDates,
      calendarName: `تذكير ${doc.title}`,
    });
    downloadTextFile(
      `wathaiqi-${doc.id}.ics`,
      ics,
      'text/calendar;charset=utf-8'
    );
    onToast('تم تنزيل ملف التذكير (.ics) لهذه الوثيقة.');
  };

  const handleAttachChange = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const compressed = await compressImageFile(file);
      onUpdateAttachment(doc.id, compressed);
      onToast('تم تحديث صورة الوثيقة محليًا.');
    } catch (err) {
      onToast(err instanceof Error ? err.message : 'تعذر إرفاق الصورة.');
    } finally {
      e.target.value = '';
    }
  };

  const handleAddTask = (e: React.FormEvent) => {
    e.preventDefault();
    if (!newTask.trim()) return;
    onAddChecklist(doc.id, newTask);
    setNewTask('');
  };

  const statusColor =
    doc.status === 'expired' || doc.status === 'urgent'
      ? 'text-[var(--status-danger)]'
      : doc.status === 'warning'
      ? 'text-[var(--status-warning)]'
      : 'text-[var(--status-safe)]';

  return (
    <>
      <div className="fixed inset-0 z-40 flex justify-end bg-black/45 backdrop-blur-xs">
        <div
          className="fixed inset-0"
          onClick={onClose}
          aria-hidden="true"
        />
        <aside className="relative z-10 flex h-full w-full max-w-lg flex-col border-r border-[var(--border-subtle)] bg-[var(--bg-surface)] shadow-2xl">
          {/* Top Header */}
          <div className="flex items-start justify-between gap-3 border-b border-[var(--border-subtle)] px-5 py-4">
            <div className="min-w-0">
              <div className="flex items-center gap-2 text-xs text-[var(--text-muted)]">
                <span>{doc.holder}</span>
                <span>·</span>
                <span>{getCategoryDisplayLabel(doc)}</span>
              </div>
              <h2 className="mt-1 truncate text-lg font-bold text-[var(--text-primary)]">
                {doc.title}
              </h2>
              <p className={`mt-0.5 tabular-nums text-xs font-bold ${statusColor}`}>
                {formatDaysRemainingLabel(doc.daysRemaining)}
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

          {/* Primary Actions Strip */}
          <div className="flex flex-wrap items-center gap-2 border-b border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-5 py-3">
            <button
              type="button"
              onClick={() => onRenew(doc)}
              className="inline-flex items-center gap-1.5 rounded-lg bg-[var(--accent-primary)] px-3.5 py-2 text-xs font-semibold text-white hover:bg-[var(--accent-primary-hover)]"
            >
              <RefreshCw className="h-3.5 w-3.5" />
              تسجيل التجديد
            </button>

            <a
              href={whatsappUrl}
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--accent-primary)]"
            >
              <MessageCircle className="h-3.5 w-3.5 text-[var(--status-safe)]" />
              تذكير واتساب
            </a>

            {safeRenewalUrl && (
              <a
                href={safeRenewalUrl}
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--accent-primary)]"
              >
                <ExternalLink className="h-3.5 w-3.5 text-[var(--accent-primary)]" />
                بوابة التجديد
              </a>
            )}

            <button
              type="button"
              onClick={handleExportSingleICS}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3 py-2 text-xs font-medium text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
            >
              <CalendarPlus className="h-3.5 w-3.5" />
              .ics
            </button>
          </div>

          {/* Scrollable Body */}
          <div className="flex-1 space-y-6 overflow-y-auto p-5">
            {/* Metadata Grid */}
            <div className="grid grid-cols-2 gap-3 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-subtle)] p-4 text-xs">
              <div>
                <span className="text-[var(--text-muted)]">تاريخ الانتهاء</span>
                <div className="mt-0.5 tabular-nums font-bold text-[var(--text-primary)]">
                  {formatGregorianDate(doc.expiryDate)}
                </div>
                {settings.showHijriDates && (
                  <div className="tabular-nums text-[11px] text-[var(--text-muted)]">
                    {formatHijriDate(doc.expiryDate)}
                  </div>
                )}
              </div>

              <div>
                <span className="text-[var(--text-muted)]">التكلفة والغرامة</span>
                <div className="mt-0.5 tabular-nums font-bold text-[var(--text-primary)]">
                  {doc.estimatedCost > 0
                    ? formatCurrency(doc.estimatedCost, settings.currency)
                    : 'مجاني'}
                </div>
                {doc.latePenalty && doc.latePenalty > 0 ? (
                  <div className="tabular-nums text-[11px] text-[var(--status-warning)]">
                    غرامة تأخير: {formatCurrency(doc.latePenalty, settings.currency)}
                  </div>
                ) : null}
              </div>

              <div>
                <span className="text-[var(--text-muted)]">الرقم المرجعي</span>
                <div className="mt-0.5 font-mono tabular-nums font-semibold text-[var(--text-primary)]">
                  {doc.documentNumber || '—'}
                </div>
              </div>

              <div>
                <span className="text-[var(--text-muted)]">الجهة المصدرة</span>
                <div className="mt-0.5 font-semibold text-[var(--text-primary)]">
                  {doc.issuer || '—'}
                </div>
              </div>

              <div>
                <span className="text-[var(--text-muted)]">دورة التكرار</span>
                <div className="mt-0.5 font-semibold text-[var(--text-primary)]">
                  {RECURRENCE_LABELS[doc.recurrence]}
                </div>
              </div>

              <div>
                <span className="text-[var(--text-muted)]">التذكير المبكر والوقت</span>
                <div className="mt-0.5 tabular-nums font-semibold text-[var(--text-primary)]">
                  قبل {doc.reminderDays} يومًا · الساعة {doc.reminderTime || '09:00'}
                </div>
              </div>
            </div>

            {doc.notes && (
              <div>
                <h3 className="text-xs font-bold text-[var(--text-muted)]">ملاحظات</h3>
                <p className="mt-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] p-3 text-xs leading-relaxed text-[var(--text-secondary)]">
                  {doc.notes}
                </p>
              </div>
            )}

            {/* Local Image Attachment */}
            <div>
              <div className="flex items-center justify-between">
                <h3 className="text-xs font-bold text-[var(--text-muted)]">
                  الصورة المرجعية (محفوظة محليًا)
                </h3>
                <button
                  type="button"
                  onClick={() => attachRef.current?.click()}
                  className="inline-flex items-center gap-1 text-xs font-semibold text-[var(--accent-primary)] hover:underline"
                >
                  <Paperclip className="h-3 w-3" />
                  {doc.attachment ? 'تغيير الصورة' : 'إرفاق صورة'}
                </button>
                <input
                  ref={attachRef}
                  type="file"
                  accept="image/*"
                  onChange={handleAttachChange}
                  className="hidden"
                />
              </div>

              {doc.attachment && isValidImageDataUrl(doc.attachment.dataUrl) ? (
                <div className="mt-2 overflow-hidden rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-subtle)]">
                  <button
                    type="button"
                    onClick={() => setShowLightbox(true)}
                    className="block w-full overflow-hidden"
                  >
                    <img
                      src={doc.attachment.dataUrl}
                      alt={doc.title}
                      className="max-h-48 w-full object-cover transition-transform hover:scale-[1.02]"
                    />
                  </button>
                  <div className="flex items-center justify-between px-3 py-2 text-[11px] text-[var(--text-muted)]">
                    <span className="truncate">{doc.attachment.name}</span>
                    <button
                      type="button"
                      onClick={() => {
                        onUpdateAttachment(doc.id, undefined);
                        onToast('تم حذف الصورة المرفقة.');
                      }}
                      className="font-semibold text-[var(--status-danger)] hover:underline"
                    >
                      إزالة
                    </button>
                  </div>
                </div>
              ) : (
                <p className="mt-1.5 text-xs text-[var(--text-muted)]">
                  لا توجد صورة مرفقة بعد. يمكنك حفظ نسخة مرجعية مضغوطة على جهازك فقط.
                </p>
              )}
            </div>

            {/* Interactive Checklist */}
            <div>
              <h3 className="text-xs font-bold text-[var(--text-muted)]">
                قائمة خطوات التجديد ({doc.checklist.filter((c) => c.done).length}/
                {doc.checklist.length})
              </h3>

              <div className="mt-2 space-y-1.5">
                {doc.checklist.map((item) => (
                  <div
                    key={item.id}
                    className="flex items-center justify-between gap-2 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2"
                  >
                    <button
                      type="button"
                      onClick={() => onToggleChecklist(doc.id, item.id)}
                      className="flex flex-1 items-center gap-2.5 text-right text-xs"
                    >
                      <span
                        className={`inline-flex h-4 w-4 shrink-0 items-center justify-center rounded border ${
                          item.done
                            ? 'border-[var(--accent-primary)] bg-[var(--accent-primary)] text-white'
                            : 'border-[var(--border-strong)] bg-[var(--bg-surface)]'
                        }`}
                      >
                        {item.done && <Check className="h-3 w-3" />}
                      </span>
                      <span
                        className={
                          item.done
                            ? 'text-[var(--text-muted)] line-through'
                            : 'text-[var(--text-primary)]'
                        }
                      >
                        {item.label}
                      </span>
                    </button>
                    <button
                      type="button"
                      onClick={() => onRemoveChecklist(doc.id, item.id)}
                      className="text-[var(--text-muted)] hover:text-[var(--status-danger)]"
                    >
                      <X className="h-3.5 w-3.5" />
                    </button>
                  </div>
                ))}
              </div>

              <form onSubmit={handleAddTask} className="mt-2 flex gap-2">
                <input
                  type="text"
                  value={newTask}
                  onChange={(e) => setNewTask(e.target.value)}
                  placeholder="أضف خطوة جديدة..."
                  className="flex-1 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-1.5 text-xs text-[var(--text-primary)]"
                />
                <button
                  type="submit"
                  className="inline-flex items-center gap-1 rounded-lg border border-[var(--border-subtle)] px-2.5 py-1.5 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--accent-primary)]"
                >
                  <Plus className="h-3.5 w-3.5" />
                  إضافة
                </button>
              </form>
            </div>

            {/* Renewal History */}
            <div>
              <div className="flex items-center gap-1.5 text-xs font-bold text-[var(--text-muted)]">
                <History className="h-3.5 w-3.5" />
                <span>سجل التجديدات السابقة ({doc.history.length})</span>
              </div>
              {doc.history.length === 0 ? (
                <p className="mt-1.5 text-xs text-[var(--text-muted)]">
                  لم يتم تسجيل أي تجديد سابق لهذه الوثيقة بعد.
                </p>
              ) : (
                <div className="mt-2 space-y-2">
                  {doc.history.map((rec) => (
                    <div
                      key={rec.id}
                      className="rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] p-3 text-xs"
                    >
                      <div className="flex items-center justify-between">
                        <span className="tabular-nums font-semibold text-[var(--text-primary)]">
                          تم التجديد في {formatGregorianDate(rec.renewedAt)}
                        </span>
                        <span className="tabular-nums font-bold text-[var(--accent-primary)]">
                          {formatCurrency(rec.cost, settings.currency)}
                        </span>
                      </div>
                      <div className="mt-1 tabular-nums text-[11px] text-[var(--text-muted)]">
                        من {formatGregorianDate(rec.previousExpiry)} ← إلى{' '}
                        {formatGregorianDate(rec.newExpiry)}
                      </div>
                      {rec.note && (
                        <p className="mt-1 text-[11px] text-[var(--text-secondary)]">
                          {rec.note}
                        </p>
                      )}
                    </div>
                  ))}
                </div>
              )}
            </div>
          </div>

          {/* Footer Edit / Delete */}
          <div className="flex items-center justify-between border-t border-[var(--border-subtle)] px-5 py-3.5">
            <button
              type="button"
              onClick={() => onEdit(doc)}
              className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] px-3.5 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)]"
            >
              <Edit3 className="h-3.5 w-3.5" />
              تعديل البيانات
            </button>

            {!confirmDelete ? (
              <button
                type="button"
                onClick={() => setConfirmDelete(true)}
                className="inline-flex items-center gap-1.5 rounded-lg px-3 py-2 text-xs font-semibold text-[var(--status-danger)] hover:bg-[var(--status-danger-soft)]"
              >
                <Trash2 className="h-3.5 w-3.5" />
                حذف الوثيقة
              </button>
            ) : (
              <div className="flex items-center gap-2 text-xs">
                <button
                  type="button"
                  onClick={() => onDelete(doc.id)}
                  className="rounded-lg bg-[var(--status-danger)] px-3 py-1.5 font-semibold text-white"
                >
                  تأكيد الحذف
                </button>
                <button
                  type="button"
                  onClick={() => setConfirmDelete(false)}
                  className="text-[var(--text-secondary)]"
                >
                  إلغاء
                </button>
              </div>
            )}
          </div>
        </aside>
      </div>

      {/* Attachment Lightbox */}
      {showLightbox && doc.attachment && isValidImageDataUrl(doc.attachment.dataUrl) && (
        <div
          onClick={() => setShowLightbox(false)}
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-4"
        >
          <div className="relative max-h-[90vh] max-w-3xl">
            <button
              type="button"
              onClick={() => setShowLightbox(false)}
              className="absolute left-3 top-3 inline-flex h-9 w-9 items-center justify-center rounded-full bg-black/60 text-white hover:bg-black/80"
            >
              <X className="h-5 w-5" />
            </button>
            <img
              src={doc.attachment.dataUrl}
              alt={doc.title}
              className="max-h-[85vh] rounded-xl object-contain"
              onClick={(e) => e.stopPropagation()}
            />
          </div>
        </div>
      )}
    </>
  );
};
