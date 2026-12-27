import React, { useEffect, useMemo, useState } from 'react';
import {
  CheckCircle2,
  ClipboardList,
  MessageCircle,
  Plus,
  Search,
  Stethoscope,
  Trash2,
  UserPlus,
} from 'lucide-react';

interface ClinicPatient {
  id: string;
  fullName: string;
  phone: string;
  diagnosis: string;
  treatmentName: string;
  dosage: string;
  endDate: string; // YYYY-MM-DD
  completed: boolean;
}

const STORAGE_KEY = 'wathaiqi:workspace_clinic_v1';

function loadClinicData(): ClinicPatient[] {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw);
      if (Array.isArray(parsed)) return parsed;
    }
  } catch {
    // Ignore parse error
  }
  return [];
}

function daysDiffFromToday(iso: string): number {
  const today = new Date();
  const base = new Date(
    today.getFullYear(),
    today.getMonth(),
    today.getDate()
  );
  const [y, m, d] = iso.split('-').map(Number);
  if (!y || !m || !d) return 0;
  const target = new Date(y, m - 1, d);
  return Math.round((target.getTime() - base.getTime()) / (1000 * 60 * 60 * 24));
}

export const ClinicWorkspaceView: React.FC<{
  onToast: (msg: string) => void;
}> = ({ onToast }) => {
  const [patients, setPatients] = useState<ClinicPatient[]>(loadClinicData);
  const [search, setSearch] = useState('');
  const [filter, setFilter] = useState<'all' | 'active' | 'urgent' | 'done'>(
    'all'
  );
  const [showAdd, setShowAdd] = useState(false);

  const [fullName, setFullName] = useState('');
  const [phone, setPhone] = useState('');
  const [diagnosis, setDiagnosis] = useState('');
  const [treatmentName, setTreatmentName] = useState('');
  const [dosage, setDosage] = useState('قرص كل 12 ساعة');
  const [endDate, setEndDate] = useState(() => {
    const d = new Date(Date.now() + 7 * 86400000);
    return d.toISOString().slice(0, 10);
  });

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(patients));
    } catch {
      // Ignore storage error
    }
  }, [patients]);

  const stats = useMemo(() => {
    let active = 0;
    let urgent = 0;
    let completed = 0;
    for (const p of patients) {
      if (p.completed) {
        completed += 1;
      } else {
        active += 1;
        if (daysDiffFromToday(p.endDate) <= 3) urgent += 1;
      }
    }
    return { total: patients.length, active, urgent, completed };
  }, [patients]);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return patients.filter((p) => {
      const diff = daysDiffFromToday(p.endDate);
      if (filter === 'active' && p.completed) return false;
      if (filter === 'urgent' && (p.completed || diff > 3)) return false;
      if (filter === 'done' && !p.completed) return false;
      if (q) {
        return (
          p.fullName.toLowerCase().includes(q) ||
          p.treatmentName.toLowerCase().includes(q) ||
          p.diagnosis.toLowerCase().includes(q) ||
          p.phone.includes(q)
        );
      }
      return true;
    });
  }, [patients, search, filter]);

  const handleAddPatient = (e: React.FormEvent) => {
    e.preventDefault();
    if (!fullName.trim() || !treatmentName.trim()) return;
    const item: ClinicPatient = {
      id: `${Date.now()}`,
      fullName: fullName.trim(),
      phone: phone.trim(),
      diagnosis: diagnosis.trim(),
      treatmentName: treatmentName.trim(),
      dosage: dosage.trim(),
      endDate,
      completed: false,
    };
    setPatients((prev) => [item, ...prev]);
    setFullName('');
    setPhone('');
    setDiagnosis('');
    setTreatmentName('');
    setShowAdd(false);
    onToast('تمت إضافة ملف المريض والخطة العلاجية.');
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4 border-b border-[var(--border-subtle)] pb-4">
        <div>
          <h1 className="text-xl font-bold text-[var(--text-primary)]">
            لوحة الدكتور والعيادة
          </h1>
          <p className="text-xs text-[var(--text-muted)]">
            إدارة ملفات المرضى، الخطط العلاجية، ومواعيد انتهاء الجلسات من نفس الحساب
          </p>
        </div>

        <button
          type="button"
          onClick={() => setShowAdd((v) => !v)}
          className="inline-flex items-center gap-2 whitespace-nowrap rounded-xl bg-sky-600 px-4 py-2.5 text-xs font-bold text-white transition-colors hover:bg-sky-700"
        >
          <UserPlus className="h-4 w-4" />
          {showAdd ? 'إغلاق النموذج' : 'إضافة مريض وخطة علاج'}
        </button>
      </div>

      {/* KPI Strip */}
      <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="text-xs text-[var(--text-muted)]">إجمالي المرضى</div>
          <div className="mt-1 tabular-nums text-2xl font-bold text-[var(--text-primary)]">
            {stats.total}
          </div>
        </div>
        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="text-xs text-[var(--text-muted)]">خطط نشطة</div>
          <div className="mt-1 tabular-nums text-2xl font-bold text-sky-600 dark:text-sky-400">
            {stats.active}
          </div>
        </div>
        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="text-xs text-[var(--text-muted)]">
            تنتهي خلال 3 أيام / متأخرة
          </div>
          <div className="mt-1 tabular-nums text-2xl font-bold text-[var(--status-danger)]">
            {stats.urgent}
          </div>
        </div>
        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="text-xs text-[var(--text-muted)]">مكتملة</div>
          <div className="mt-1 tabular-nums text-2xl font-bold text-[var(--status-safe)]">
            {stats.completed}
          </div>
        </div>
      </div>

      {showAdd && (
        <form
          onSubmit={handleAddPatient}
          className="space-y-4 rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-5"
        >
          <div className="flex items-center gap-2 text-sm font-bold text-[var(--text-primary)]">
            <Stethoscope className="h-4 w-4 text-sky-600" />
            تسجيل مريض وخطة علاجية جديدة
          </div>
          <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                اسم المريض *
              </label>
              <input
                type="text"
                required
                value={fullName}
                onChange={(e) => setFullName(e.target.value)}
                placeholder="مثال: خالد أحمد"
                className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
              />
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                رقم الجوال
              </label>
              <input
                type="tel"
                value={phone}
                onChange={(e) => setPhone(e.target.value)}
                placeholder="05xxxxxxxx"
                className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
              />
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                التشخيص / الملاحظة
              </label>
              <input
                type="text"
                value={diagnosis}
                onChange={(e) => setDiagnosis(e.target.value)}
                placeholder="مثال: متابعة ضغط أو التهاب"
                className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
              />
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                اسم العلاج / الإجراء *
              </label>
              <input
                type="text"
                required
                value={treatmentName}
                onChange={(e) => setTreatmentName(e.target.value)}
                placeholder="مثال: مضاد حيوي أو جلسة مراجعة"
                className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
              />
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                الجرعة / التعليمات
              </label>
              <input
                type="text"
                value={dosage}
                onChange={(e) => setDosage(e.target.value)}
                className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
              />
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold text-[var(--text-secondary)]">
                تاريخ انتهاء الخطة / المراجعة
              </label>
              <input
                type="date"
                value={endDate}
                onChange={(e) => setEndDate(e.target.value)}
                className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
              />
            </div>
          </div>
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setShowAdd(false)}
              className="rounded-xl border border-[var(--border-subtle)] px-4 py-2 text-xs font-semibold text-[var(--text-secondary)]"
            >
              إلغاء
            </button>
            <button
              type="submit"
              className="inline-flex items-center gap-1.5 rounded-xl bg-sky-600 px-4 py-2 text-xs font-bold text-white hover:bg-sky-700"
            >
              <Plus className="h-3.5 w-3.5" />
              حفظ في العيادة
            </button>
          </div>
        </form>
      )}

      {/* Search & Filters */}
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="relative min-w-[240px] flex-1">
          <Search className="pointer-events-none absolute right-3 top-1/2 h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]" />
          <input
            type="search"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="ابحث باسم المريض، العلاج، أو رقم الهاتف..."
            className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] py-2 pr-9 pl-3 text-xs text-[var(--text-primary)]"
          />
        </div>

        <div className="flex items-center gap-1 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-subtle)] p-1">
          {(
            [
              ['all', 'الكل'],
              ['active', 'نشطة'],
              ['urgent', 'تحتاج متابعة'],
              ['done', 'مكتملة'],
            ] as const
          ).map(([id, label]) => (
            <button
              key={id}
              type="button"
              onClick={() => setFilter(id)}
              className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition-colors ${
                filter === id
                  ? 'bg-[var(--bg-surface)] text-[var(--text-primary)] shadow-sm'
                  : 'text-[var(--text-muted)] hover:text-[var(--text-primary)]'
              }`}
            >
              {label}
            </button>
          ))}
        </div>
      </div>

      {/* Patient list */}
      {filtered.length === 0 ? (
        <div className="rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-10 text-center">
          <ClipboardList className="mx-auto h-9 w-9 text-[var(--text-muted)]" />
          <div className="mt-2 text-sm font-bold text-[var(--text-primary)]">
            لا توجد ملفات مرضى مطابقة
          </div>
          <p className="mt-1 text-xs text-[var(--text-muted)]">
            أضف مريضاً جديداً مع خطته العلاجية وتاريخ المراجعة لمتابعته هنا.
          </p>
        </div>
      ) : (
        <div className="divide-y divide-[var(--border-subtle)] rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
          {filtered.map((p) => {
            const diff = daysDiffFromToday(p.endDate);
            const stateLabel = p.completed
              ? 'مكتمل'
              : diff < 0
                ? `متأخر ${Math.abs(diff)} يوم`
                : diff === 0
                  ? 'موعد اليوم'
                  : `متبقي ${diff} يوم`;
            const stateColor = p.completed
              ? 'text-[var(--status-safe)]'
              : diff <= 3
                ? 'text-[var(--status-danger)]'
                : 'text-sky-600 dark:text-sky-400';

            const whatsappUrl = `https://wa.me/${p.phone.replace(/\D/g, '')}?text=${encodeURIComponent(
              `مرحباً ${p.fullName}، تذكير من العيادة بموعد متابعة الخطة العلاجية (${p.treatmentName}) بتاريخ ${p.endDate}.`
            )}`;

            return (
              <div
                key={p.id}
                className="flex flex-wrap items-center justify-between gap-4 p-4"
              >
                <div className="min-w-0 flex-1 space-y-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="text-sm font-bold text-[var(--text-primary)]">
                      {p.fullName}
                    </span>
                    <span className="text-xs text-[var(--text-muted)]">·</span>
                    <span className="text-xs font-semibold text-[var(--text-secondary)]">
                      {p.treatmentName}
                    </span>
                    <span className="text-xs text-[var(--text-muted)]">·</span>
                    <span className={`tabular-nums text-xs font-bold ${stateColor}`}>
                      {stateLabel}
                    </span>
                  </div>
                  <div className="text-xs text-[var(--text-muted)]">
                    {p.dosage} · الانتهاء {p.endDate}
                    {p.diagnosis ? ` · ${p.diagnosis}` : ''}
                    {p.phone ? ` · ${p.phone}` : ''}
                  </div>
                </div>

                <div className="flex items-center gap-2">
                  {p.phone && (
                    <a
                      href={whatsappUrl}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="inline-flex items-center gap-1 rounded-lg border border-[var(--border-subtle)] px-2.5 py-1.5 text-xs font-semibold text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
                    >
                      <MessageCircle className="h-3.5 w-3.5" />
                      واتساب
                    </a>
                  )}
                  <button
                    type="button"
                    onClick={() =>
                      setPatients((prev) =>
                        prev.map((row) =>
                          row.id === p.id
                            ? { ...row, completed: !row.completed }
                            : row
                        )
                      )
                    }
                    className="inline-flex items-center gap-1 rounded-lg border border-[var(--border-subtle)] px-2.5 py-1.5 text-xs font-semibold text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
                  >
                    <CheckCircle2 className="h-3.5 w-3.5" />
                    {p.completed ? 'إعادة تنشيط' : 'إكمال'}
                  </button>
                  <button
                    type="button"
                    aria-label="حذف"
                    onClick={() => {
                      setPatients((prev) => prev.filter((row) => row.id !== p.id));
                      onToast('تم حذف سجل المريض.');
                    }}
                    className="inline-flex h-8 w-8 items-center justify-center rounded-lg border border-[var(--border-subtle)] text-[var(--text-muted)] hover:text-[var(--status-danger)]"
                  >
                    <Trash2 className="h-3.5 w-3.5" />
                  </button>
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
};
