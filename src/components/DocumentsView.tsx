import React, { useMemo, useState } from 'react';
import {
  ExternalLink,
  FileText,
  Paperclip,
  Plus,
  RefreshCw,
  Search,
  SlidersHorizontal,
} from 'lucide-react';
import { CATEGORY_LABELS, getCategoryDisplayLabel, RECURRENCE_LABELS } from '../data/presets';
import type {
  AppSettings,
  ComputedDocument,
  DocumentCategory,
  DocumentStatus,
} from '../types/document';
import {
  formatCurrency,
  formatDaysRemainingLabel,
  formatGregorianDate,
  formatHijriDate,
} from '../utils/dates';
import { sanitizeExternalUrl } from '../utils/security';

export type DocumentStatusFilter =
  | 'all'
  | 'action'
  | 'urgent_expired'
  | DocumentStatus;

interface DocumentsViewProps {
  documents: ComputedDocument[];
  holders: string[];
  settings: AppSettings;
  statusFilter?: DocumentStatusFilter;
  onStatusFilterChange?: (filter: DocumentStatusFilter) => void;
  onAddNew: () => void;
  onOpenDetail: (doc: ComputedDocument) => void;
  onQuickRenew: (doc: ComputedDocument) => void;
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

export const DocumentsView: React.FC<DocumentsViewProps> = ({
  documents,
  holders,
  settings,
  statusFilter: controlledFilter,
  onStatusFilterChange,
  onAddNew,
  onOpenDetail,
  onQuickRenew,
}) => {
  const [query, setQuery] = useState('');
  const [internalFilter, setInternalFilter] =
    useState<DocumentStatusFilter>('all');
  const statusFilter = controlledFilter ?? internalFilter;
  const setStatusFilter = (next: DocumentStatusFilter) => {
    setInternalFilter(next);
    onStatusFilterChange?.(next);
  };
  const [categoryFilter, setCategoryFilter] = useState<DocumentCategory | 'all'>('all');
  const [holderFilter, setHolderFilter] = useState<string>('all');

  const counts = useMemo(() => {
    return {
      all: documents.length,
      action: documents.filter((d) => d.status !== 'safe').length,
      urgent_expired: documents.filter(
        (d) => d.status === 'expired' || d.status === 'urgent'
      ).length,
      expired: documents.filter((d) => d.status === 'expired').length,
      urgent: documents.filter((d) => d.status === 'urgent').length,
      warning: documents.filter((d) => d.status === 'warning').length,
      safe: documents.filter((d) => d.status === 'safe').length,
    };
  }, [documents]);

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return documents.filter((doc) => {
      if (statusFilter === 'action' && doc.status === 'safe') return false;
      if (
        statusFilter === 'urgent_expired' &&
        doc.status !== 'expired' &&
        doc.status !== 'urgent'
      ) {
        return false;
      }
      if (
        statusFilter !== 'all' &&
        statusFilter !== 'action' &&
        statusFilter !== 'urgent_expired' &&
        doc.status !== statusFilter
      ) {
        return false;
      }
      if (categoryFilter !== 'all' && doc.category !== categoryFilter) {
        return false;
      }
      if (holderFilter !== 'all' && doc.holder !== holderFilter) {
        return false;
      }
      if (q) {
        const haystack = [
          doc.title,
          doc.holder,
          doc.issuer ?? '',
          doc.documentNumber ?? '',
          doc.notes ?? '',
          getCategoryDisplayLabel(doc),
        ]
          .join(' ')
          .toLowerCase();
        if (!haystack.includes(q)) return false;
      }
      return true;
    });
  }, [documents, query, statusFilter, categoryFilter, holderFilter]);

  const statusTabs: { id: DocumentStatusFilter; label: string; count: number }[] = [
    { id: 'all', label: 'الكل', count: counts.all },
    { id: 'action', label: 'تحتاج متابعة', count: counts.action },
    { id: 'urgent_expired', label: 'عاجلة ومنتهية', count: counts.urgent_expired },
    { id: 'warning', label: 'قريبة', count: counts.warning },
    { id: 'expired', label: 'منتهية', count: counts.expired },
    { id: 'urgent', label: 'عاجل', count: counts.urgent },
    { id: 'safe', label: 'سارية', count: counts.safe },
  ];

  return (
    <div className="space-y-5">
      {/* Header */}
      <div className="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[var(--text-primary)]">
            الوثائق والالتزامات
          </h1>
          <p className="mt-1 text-sm text-[var(--text-secondary)]">
            سجل كامل للوثائق الرسمية، المركبات، العقود، والاشتراكات مع البحث والتصفية السريعة.
          </p>
        </div>
        <button
          type="button"
          onClick={onAddNew}
          className="inline-flex items-center justify-center gap-1.5 rounded-lg bg-[var(--accent-primary)] px-4 py-2 text-xs font-semibold text-white transition-colors hover:bg-[var(--accent-primary-hover)]"
        >
          <Plus className="h-4 w-4" />
          إضافة وثيقة
        </button>
      </div>

      {/* Filters Bar */}
      <div className="space-y-3 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
        {/* Segmented Status Tabs */}
        <div className="flex flex-wrap items-center gap-1 border-b border-[var(--border-subtle)] pb-3">
          {statusTabs.map((tab) => {
            const active = statusFilter === tab.id;
            return (
              <button
                key={tab.id}
                type="button"
                onClick={() => setStatusFilter(tab.id)}
                className={`inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-semibold transition-colors ${
                  active
                    ? 'bg-[var(--accent-primary)] text-white'
                    : 'text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] hover:text-[var(--text-primary)]'
                }`}
              >
                <span>{tab.label}</span>
                <span
                  className={`tabular-nums text-[11px] ${
                    active ? 'text-white/80' : 'text-[var(--text-muted)]'
                  }`}
                >
                  {tab.count}
                </span>
              </button>
            );
          })}
        </div>

        {/* Search + Dropdown Filters */}
        <div className="grid grid-cols-1 gap-3 md:grid-cols-12">
          <div className="relative md:col-span-6">
            <Search className="pointer-events-none absolute right-3 top-1/2 h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]" />
            <input
              type="text"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="ابحث بالاسم، الرقم المرجعي، الجهة، أو الملاحظات..."
              className="w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] py-2 pl-3 pr-9 text-sm text-[var(--text-primary)] placeholder:text-[var(--text-muted)] focus:border-[var(--accent-primary)] focus:outline-none"
            />
          </div>

          <div className="md:col-span-3">
            <div className="relative flex items-center">
              <SlidersHorizontal className="pointer-events-none absolute right-3 h-3.5 w-3.5 text-[var(--text-muted)]" />
              <select
                value={categoryFilter}
                onChange={(e) =>
                  setCategoryFilter(e.target.value as DocumentCategory | 'all')
                }
                className="w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] py-2 pl-3 pr-9 text-xs font-medium text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
              >
                <option value="all">جميع الفئات</option>
                {(Object.keys(CATEGORY_LABELS) as DocumentCategory[]).map((cat) => (
                  <option key={cat} value={cat}>
                    {CATEGORY_LABELS[cat]}
                  </option>
                ))}
              </select>
            </div>
          </div>

          <div className="md:col-span-3">
            <select
              value={holderFilter}
              onChange={(e) => setHolderFilter(e.target.value)}
              className="w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-xs font-medium text-[var(--text-primary)] focus:border-[var(--accent-primary)] focus:outline-none"
            >
              <option value="all">جميع الملاك / الملفات</option>
              {holders.map((h) => (
                <option key={h} value={h}>
                  {h}
                </option>
              ))}
            </select>
          </div>
        </div>
      </div>

      {/* Results List */}
      <div className="overflow-hidden rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
        {filtered.length === 0 ? (
          <div className="flex flex-col items-center justify-center px-6 py-14 text-center">
            <FileText className="h-9 w-9 text-[var(--text-muted)]" />
            <p className="mt-3 text-sm font-semibold text-[var(--text-primary)]">
              لا توجد نتائج مطابقة
            </p>
            <p className="mt-1 text-xs text-[var(--text-muted)]">
              جرّب تغيير كلمات البحث أو إعادة تعيين الفلاتر، أو أضف وثيقة جديدة.
            </p>
          </div>
        ) : (
          <div className="divide-y divide-[var(--border-subtle)]">
            {filtered.map((doc) => {
              const safeUrl = sanitizeExternalUrl(doc.renewalUrl);
              const doneChecklist = doc.checklist.filter((c) => c.done).length;
              return (
                <div
                  key={doc.id}
                  onClick={() => onOpenDetail(doc)}
                  className="flex cursor-pointer flex-col gap-3 px-5 py-4 transition-colors hover:bg-[var(--bg-surface-hover)] md:flex-row md:items-center md:justify-between"
                >
                  <div className="min-w-0 flex-1">
                    <div className="flex flex-wrap items-center gap-2">
                      <span
                        className={`h-2 w-2 shrink-0 rounded-full ${STATUS_DOT[doc.status]}`}
                      />
                      <h3 className="text-sm font-bold text-[var(--text-primary)]">
                        {doc.title}
                      </h3>
                      {doc.attachment && (
                        <Paperclip
                          className="h-3.5 w-3.5 text-[var(--text-muted)]"
                          aria-label="مرفق صورة"
                        />
                      )}
                    </div>
                    <div className="mt-1 flex flex-wrap items-center gap-x-2 gap-y-0.5 text-xs text-[var(--text-muted)]">
                      <span>{doc.holder}</span>
                      <span>·</span>
                      <span>{getCategoryDisplayLabel(doc)}</span>
                      {doc.reminderTime && (
                        <>
                          <span>·</span>
                          <span className="tabular-nums">الساعة {doc.reminderTime}</span>
                        </>
                      )}
                      {doc.issuer && (
                        <>
                          <span>·</span>
                          <span>{doc.issuer}</span>
                        </>
                      )}
                      {doc.documentNumber && (
                        <>
                          <span>·</span>
                          <span className="tabular-nums font-mono text-[11px]">
                            {doc.documentNumber}
                          </span>
                        </>
                      )}
                      <span>·</span>
                      <span>{RECURRENCE_LABELS[doc.recurrence]}</span>
                      {doc.checklist.length > 0 && (
                        <>
                          <span>·</span>
                          <span className="tabular-nums">
                            المهام: {doneChecklist}/{doc.checklist.length}
                          </span>
                        </>
                      )}
                    </div>
                  </div>

                  <div
                    className="flex shrink-0 flex-wrap items-center justify-between gap-4 md:justify-end"
                    onClick={(e) => e.stopPropagation()}
                  >
                    <div className="text-right md:text-left">
                      <div
                        className={`tabular-nums text-xs font-bold ${STATUS_TEXT[doc.status]}`}
                      >
                        {formatDaysRemainingLabel(doc.daysRemaining)}
                      </div>
                      <div className="mt-0.5 tabular-nums text-[11px] text-[var(--text-muted)]">
                        {formatGregorianDate(doc.expiryDate)}
                        {settings.showHijriDates
                          ? ` · ${formatHijriDate(doc.expiryDate)}`
                          : ''}
                      </div>
                    </div>

                    <div className="min-w-[84px] text-left">
                      <div className="tabular-nums text-xs font-semibold text-[var(--text-primary)]">
                        {doc.estimatedCost > 0
                          ? formatCurrency(doc.estimatedCost, settings.currency)
                          : 'مجاني'}
                      </div>
                      {doc.latePenalty && doc.latePenalty > 0 ? (
                        <div className="tabular-nums text-[11px] text-[var(--status-warning)]">
                          غرامة {formatCurrency(doc.latePenalty, settings.currency)}
                        </div>
                      ) : null}
                    </div>

                    <div className="flex items-center gap-1.5">
                      {safeUrl && (
                        <a
                          href={safeUrl}
                          target="_blank"
                          rel="noopener noreferrer"
                          title="بوابة التجديد الرسمية"
                          className="inline-flex h-8 w-8 items-center justify-center rounded-lg border border-[var(--border-subtle)] text-[var(--text-secondary)] hover:border-[var(--border-strong)] hover:text-[var(--accent-primary)]"
                        >
                          <ExternalLink className="h-3.5 w-3.5" />
                        </a>
                      )}
                      <button
                        type="button"
                        onClick={() => onQuickRenew(doc)}
                        className="inline-flex items-center gap-1 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-1.5 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--accent-primary)] hover:text-[var(--accent-primary)]"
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
      </div>
    </div>
  );
};
