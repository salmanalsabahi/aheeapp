import React, { useEffect, useMemo, useState } from 'react';
import {
  MessageCircle,
  Minus,
  Pill,
  Plus,
  Search,
  Trash2,
} from 'lucide-react';

interface DrugItem {
  id: string;
  tradeName: string;
  genericName: string;
  batchNumber: string;
  stockCount: number;
  minStockAlert: number;
  expiryDate: string; // YYYY-MM-DD
  requiresPrescription: boolean;
}

interface DispenseRecord {
  id: string;
  patientName: string;
  drugName: string;
  dosageInstruction: string;
  durationDays: number;
  dispensedAt: string;
}

const STORAGE_KEY = 'wathaiqi:workspace_pharmacist_v1';

interface StoredPharmacy {
  drugs: DrugItem[];
  dispenses: DispenseRecord[];
}

function loadPharmacyData(): StoredPharmacy {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw) as StoredPharmacy;
      return {
        drugs: Array.isArray(parsed.drugs) ? parsed.drugs : [],
        dispenses: Array.isArray(parsed.dispenses) ? parsed.dispenses : [],
      };
    }
  } catch {
    // Ignore storage read error
  }
  return { drugs: [], dispenses: [] };
}

function daysToExpiry(iso: string): number {
  const now = new Date();
  const base = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const [y, m, d] = iso.split('-').map(Number);
  if (!y || !m || !d) return 180;
  return Math.round(
    (new Date(y, m - 1, d).getTime() - base.getTime()) / (1000 * 60 * 60 * 24)
  );
}

export const PharmacistWorkspaceView: React.FC<{
  onToast: (msg: string) => void;
}> = ({ onToast }) => {
  const initial = useMemo(() => loadPharmacyData(), []);
  const [drugs, setDrugs] = useState<DrugItem[]>(initial.drugs);
  const [dispenses, setDispenses] = useState<DispenseRecord[]>(
    initial.dispenses
  );
  const [subTab, setSubTab] = useState<'inventory' | 'dispense'>('inventory');
  const [search, setSearch] = useState('');
  const [filter, setFilter] = useState<'all' | 'expiring' | 'low' | 'rx'>(
    'all'
  );
  const [showAddDrug, setShowAddDrug] = useState(false);

  // Add drug form
  const [tradeName, setTradeName] = useState('');
  const [genericName, setGenericName] = useState('');
  const [batchNumber, setBatchNumber] = useState('');
  const [stockCount, setStockCount] = useState(20);
  const [minStockAlert, setMinStockAlert] = useState(5);
  const [expiryDate, setExpiryDate] = useState(() => {
    const d = new Date(Date.now() + 180 * 86400000);
    return d.toISOString().slice(0, 10);
  });
  const [requiresRx, setRequiresRx] = useState(false);

  // Dispense form
  const [patientName, setPatientName] = useState('');
  const [dispenseDrug, setDispenseDrug] = useState('');
  const [dosageInstruction, setDosageInstruction] = useState(
    'قرص كل 8 ساعات بعد الأكل'
  );
  const [durationDays, setDurationDays] = useState(7);
  const [deductStock, setDeductStock] = useState(true);

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify({ drugs, dispenses }));
    } catch {
      // Ignore storage error
    }
  }, [drugs, dispenses]);

  const stats = useMemo(() => {
    let expiring = 0;
    let low = 0;
    for (const d of drugs) {
      if (daysToExpiry(d.expiryDate) <= 30) expiring += 1;
      if (d.stockCount <= d.minStockAlert) low += 1;
    }
    return { total: drugs.length, expiring, low };
  }, [drugs]);

  const filteredDrugs = useMemo(() => {
    const q = search.trim().toLowerCase();
    return drugs
      .filter((d) => {
        const diff = daysToExpiry(d.expiryDate);
        if (filter === 'expiring' && diff > 30) return false;
        if (filter === 'low' && d.stockCount > d.minStockAlert) return false;
        if (filter === 'rx' && !d.requiresPrescription) return false;
        if (q) {
          return (
            d.tradeName.toLowerCase().includes(q) ||
            d.genericName.toLowerCase().includes(q) ||
            d.batchNumber.toLowerCase().includes(q)
          );
        }
        return true;
      })
      .sort(
        (a, b) => daysToExpiry(a.expiryDate) - daysToExpiry(b.expiryDate)
      );
  }, [drugs, filter, search]);

  const handleAddDrug = (e: React.FormEvent) => {
    e.preventDefault();
    if (!tradeName.trim()) return;
    const item: DrugItem = {
      id: `${Date.now()}`,
      tradeName: tradeName.trim(),
      genericName: genericName.trim(),
      batchNumber: batchNumber.trim(),
      stockCount: Math.max(0, stockCount),
      minStockAlert: Math.max(1, minStockAlert),
      expiryDate,
      requiresPrescription: requiresRx,
    };
    setDrugs((prev) => [item, ...prev]);
    setTradeName('');
    setGenericName('');
    setBatchNumber('');
    setShowAddDrug(false);
    onToast('تم حفظ الصنف الدوائي في المخزون.');
  };

  const handleAddDispense = (e: React.FormEvent) => {
    e.preventDefault();
    const chosenDrug =
      dispenseDrug.trim() || (drugs.length > 0 ? drugs[0].tradeName : '');
    if (!patientName.trim() || !chosenDrug) return;
    const record: DispenseRecord = {
      id: `${Date.now()}`,
      patientName: patientName.trim(),
      drugName: chosenDrug,
      dosageInstruction: dosageInstruction.trim(),
      durationDays,
      dispensedAt: new Date().toISOString().slice(0, 10),
    };
    setDispenses((prev) => [record, ...prev]);
    if (deductStock) {
      setDrugs((prev) =>
        prev.map((d) =>
          d.tradeName === chosenDrug && d.stockCount > 0
            ? { ...d, stockCount: d.stockCount - 1 }
            : d
        )
      );
    }
    setPatientName('');
    setDispenseDrug('');
    onToast('تم تسجيل صرف الوصفة وإصدار تعليمات الجرعة.');
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4 border-b border-[var(--border-subtle)] pb-4">
        <div>
          <h1 className="text-xl font-bold text-[var(--text-primary)]">
            لوحة الصيدلي والمخزون الدوائي
          </h1>
          <p className="text-xs text-[var(--text-muted)]">
            متابعة صلاحية الأدوية، تنبيهات النقص، وصرف الوصفات مع تعليمات الجرعة
          </p>
        </div>

        <div className="flex items-center gap-2">
          <div className="flex items-center gap-1 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-subtle)] p-1">
            <button
              type="button"
              onClick={() => setSubTab('inventory')}
              className={`rounded-lg px-3 py-1.5 text-xs font-semibold ${
                subTab === 'inventory'
                  ? 'bg-[var(--bg-surface)] text-[var(--text-primary)] shadow-sm'
                  : 'text-[var(--text-muted)]'
              }`}
            >
              المخزون والصلاحية
            </button>
            <button
              type="button"
              onClick={() => setSubTab('dispense')}
              className={`rounded-lg px-3 py-1.5 text-xs font-semibold ${
                subTab === 'dispense'
                  ? 'bg-[var(--bg-surface)] text-[var(--text-primary)] shadow-sm'
                  : 'text-[var(--text-muted)]'
              }`}
            >
              صرف الجرعات ({dispenses.length})
            </button>
          </div>
          {subTab === 'inventory' && (
            <button
              type="button"
              onClick={() => setShowAddDrug((v) => !v)}
              className="inline-flex items-center gap-1.5 rounded-xl bg-teal-600 px-3.5 py-2 text-xs font-bold text-white hover:bg-teal-700"
            >
              <Plus className="h-4 w-4" />
              إضافة دواء
            </button>
          )}
        </div>
      </div>

      {/* KPI Row */}
      <div className="grid grid-cols-3 gap-3">
        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="text-xs text-[var(--text-muted)]">الأصناف المسجلة</div>
          <div className="mt-1 tabular-nums text-2xl font-bold text-teal-600 dark:text-teal-400">
            {stats.total}
          </div>
        </div>
        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="text-xs text-[var(--text-muted)]">
            صلاحية خلال 30 يوم / منتهية
          </div>
          <div className="mt-1 tabular-nums text-2xl font-bold text-[var(--status-danger)]">
            {stats.expiring}
          </div>
        </div>
        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="text-xs text-[var(--text-muted)]">نقص مخزون</div>
          <div className="mt-1 tabular-nums text-2xl font-bold text-[var(--status-warning)]">
            {stats.low}
          </div>
        </div>
      </div>

      {subTab === 'inventory' ? (
        <>
          {showAddDrug && (
            <form
              onSubmit={handleAddDrug}
              className="space-y-4 rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-5"
            >
              <div className="text-sm font-bold text-[var(--text-primary)]">
                إضافة صنف دوائي للمخزون
              </div>
              <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
                <input
                  type="text"
                  required
                  value={tradeName}
                  onChange={(e) => setTradeName(e.target.value)}
                  placeholder="الاسم التجاري *"
                  className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
                />
                <input
                  type="text"
                  value={genericName}
                  onChange={(e) => setGenericName(e.target.value)}
                  placeholder="المادة الفعالة / العلمي"
                  className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
                />
                <input
                  type="text"
                  value={batchNumber}
                  onChange={(e) => setBatchNumber(e.target.value)}
                  placeholder="رقم التشغيلة (اختياري)"
                  className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
                />
                <div>
                  <label className="mb-1 block text-[11px] text-[var(--text-muted)]">
                    الكمية المتوفرة
                  </label>
                  <input
                    type="number"
                    min={0}
                    value={stockCount}
                    onChange={(e) => setStockCount(Number(e.target.value))}
                    className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
                  />
                </div>
                <div>
                  <label className="mb-1 block text-[11px] text-[var(--text-muted)]">
                    حد التنبيه للنقص
                  </label>
                  <input
                    type="number"
                    min={1}
                    value={minStockAlert}
                    onChange={(e) => setMinStockAlert(Number(e.target.value))}
                    className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
                  />
                </div>
                <div>
                  <label className="mb-1 block text-[11px] text-[var(--text-muted)]">
                    تاريخ الصلاحية
                  </label>
                  <input
                    type="date"
                    value={expiryDate}
                    onChange={(e) => setExpiryDate(e.target.value)}
                    className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
                  />
                </div>
              </div>
              <div className="flex flex-wrap items-center justify-between gap-3">
                <label className="flex items-center gap-2 text-xs font-semibold text-[var(--text-secondary)]">
                  <input
                    type="checkbox"
                    checked={requiresRx}
                    onChange={(e) => setRequiresRx(e.target.checked)}
                  />
                  يصرف بوصفة طبية فقط
                </label>
                <div className="flex gap-2">
                  <button
                    type="button"
                    onClick={() => setShowAddDrug(false)}
                    className="rounded-xl border border-[var(--border-subtle)] px-4 py-2 text-xs font-semibold text-[var(--text-secondary)]"
                  >
                    إلغاء
                  </button>
                  <button
                    type="submit"
                    className="rounded-xl bg-teal-600 px-4 py-2 text-xs font-bold text-white hover:bg-teal-700"
                  >
                    حفظ الصنف
                  </button>
                </div>
              </div>
            </form>
          )}

          <div className="flex flex-wrap items-center justify-between gap-3">
            <div className="relative min-w-[240px] flex-1">
              <Search className="pointer-events-none absolute right-3 top-1/2 h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]" />
              <input
                type="search"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder="ابحث بالاسم التجاري أو العلمي أو التشغيلة..."
                className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] py-2 pr-9 pl-3 text-xs text-[var(--text-primary)]"
              />
            </div>

            <div className="flex items-center gap-1 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-subtle)] p-1">
              {(
                [
                  ['all', 'الكل'],
                  ['expiring', 'قريب الانتهاء'],
                  ['low', 'نقص مخزون'],
                  ['rx', 'وصفة طبية'],
                ] as const
              ).map(([id, label]) => (
                <button
                  key={id}
                  type="button"
                  onClick={() => setFilter(id)}
                  className={`rounded-lg px-3 py-1 text-xs font-semibold ${
                    filter === id
                      ? 'bg-[var(--bg-surface)] text-[var(--text-primary)] shadow-sm'
                      : 'text-[var(--text-muted)]'
                  }`}
                >
                  {label}
                </button>
              ))}
            </div>
          </div>

          {filteredDrugs.length === 0 ? (
            <div className="rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-10 text-center">
              <Pill className="mx-auto h-9 w-9 text-teal-600" />
              <div className="mt-2 text-sm font-bold text-[var(--text-primary)]">
                لا توجد أصناف دوائية مطابقة
              </div>
              <p className="mt-1 text-xs text-[var(--text-muted)]">
                أضف الأدوية لمتابعة الكمية وتاريخ الصلاحية والخصم السريع عند الصرف.
              </p>
            </div>
          ) : (
            <div className="divide-y divide-[var(--border-subtle)] rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
              {filteredDrugs.map((drug) => {
                const diff = daysToExpiry(drug.expiryDate);
                const statusText =
                  diff < 0
                    ? 'منتهي الصلاحية'
                    : diff <= 30
                      ? `ينتهي خلال ${diff} يوم`
                      : drug.stockCount <= drug.minStockAlert
                        ? 'نقص مخزون'
                        : 'متوفر وآمن';
                const statusColor =
                  diff < 0
                    ? 'text-[var(--status-danger)]'
                    : diff <= 30 || drug.stockCount <= drug.minStockAlert
                      ? 'text-[var(--status-warning)]'
                      : 'text-[var(--status-safe)]';

                return (
                  <div
                    key={drug.id}
                    className="flex flex-wrap items-center justify-between gap-4 p-4"
                  >
                    <div className="min-w-0 flex-1 space-y-1">
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="text-sm font-bold text-[var(--text-primary)]">
                          {drug.tradeName}
                        </span>
                        {drug.genericName && (
                          <>
                            <span className="text-xs text-[var(--text-muted)]">·</span>
                            <span className="text-xs text-[var(--text-secondary)]">
                              {drug.genericName}
                            </span>
                          </>
                        )}
                        <span className="text-xs text-[var(--text-muted)]">·</span>
                        <span className={`text-xs font-bold ${statusColor}`}>
                          {statusText}
                        </span>
                      </div>
                      <div className="text-xs text-[var(--text-muted)]">
                        انتهاء {drug.expiryDate} ·{' '}
                        {drug.requiresPrescription ? 'وصفة طبية' : 'صرف مباشر'}
                        {drug.batchNumber ? ` · تشغيلة ${drug.batchNumber}` : ''}
                      </div>
                    </div>

                    <div className="flex items-center gap-2">
                      <button
                        type="button"
                        aria-label="صرف عبوة"
                        disabled={drug.stockCount <= 0}
                        onClick={() =>
                          setDrugs((prev) =>
                            prev.map((d) =>
                              d.id === drug.id && d.stockCount > 0
                                ? { ...d, stockCount: d.stockCount - 1 }
                                : d
                            )
                          )
                        }
                        className="inline-flex h-8 w-8 items-center justify-center rounded-lg border border-[var(--border-subtle)] text-[var(--text-secondary)] disabled:opacity-40"
                      >
                        <Minus className="h-3.5 w-3.5" />
                      </button>
                      <span className="min-w-[60px] text-center tabular-nums text-xs font-bold text-[var(--text-primary)]">
                        {drug.stockCount} عبوة
                      </span>
                      <button
                        type="button"
                        aria-label="توريد عبوة"
                        onClick={() =>
                          setDrugs((prev) =>
                            prev.map((d) =>
                              d.id === drug.id
                                ? { ...d, stockCount: d.stockCount + 1 }
                                : d
                            )
                          )
                        }
                        className="inline-flex h-8 w-8 items-center justify-center rounded-lg border border-[var(--border-subtle)] text-[var(--text-secondary)]"
                      >
                        <Plus className="h-3.5 w-3.5" />
                      </button>
                      <button
                        type="button"
                        aria-label="حذف"
                        onClick={() =>
                          setDrugs((prev) =>
                            prev.filter((d) => d.id !== drug.id)
                          )
                        }
                        className="inline-flex h-8 w-8 items-center justify-center rounded-lg text-[var(--text-muted)] hover:text-[var(--status-danger)]"
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                      </button>
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </>
      ) : (
        <div className="grid gap-6 lg:grid-cols-12">
          <form
            onSubmit={handleAddDispense}
            className="space-y-3 rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-5 lg:col-span-5"
          >
            <div className="text-sm font-bold text-[var(--text-primary)]">
              تسجيل صرف وصفة وتعليمات الجرعة
            </div>
            <input
              type="text"
              required
              value={patientName}
              onChange={(e) => setPatientName(e.target.value)}
              placeholder="اسم المريض *"
              className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
            />
            {drugs.length > 0 && (
              <select
                value={dispenseDrug}
                onChange={(e) => setDispenseDrug(e.target.value)}
                className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
              >
                <option value="">-- اختر من المخزون أو اكتب بالأسفل --</option>
                {drugs.map((d) => (
                  <option key={d.id} value={d.tradeName}>
                    {d.tradeName} (متبقي {d.stockCount})
                  </option>
                ))}
              </select>
            )}
            <input
              type="text"
              value={dispenseDrug}
              onChange={(e) => setDispenseDrug(e.target.value)}
              placeholder="اسم الدواء *"
              className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
            />
            <textarea
              rows={2}
              value={dosageInstruction}
              onChange={(e) => setDosageInstruction(e.target.value)}
              placeholder="تعليمات الجرعة للمريض"
              className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)]"
            />
            <div className="flex flex-wrap gap-1.5">
              {[
                'قرص كل 8 ساعات بعد الأكل',
                'قرص كل 12 ساعة',
                'مرة يومياً قبل النوم',
              ].map((preset) => (
                <button
                  key={preset}
                  type="button"
                  onClick={() => setDosageInstruction(preset)}
                  className="rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-2 py-1 text-[11px] font-semibold text-[var(--text-secondary)]"
                >
                  {preset}
                </button>
              ))}
            </div>
            <div className="flex items-center justify-between gap-3">
              <label className="text-xs text-[var(--text-secondary)]">
                المدة (أيام)
              </label>
              <input
                type="number"
                min={1}
                value={durationDays}
                onChange={(e) => setDurationDays(Number(e.target.value))}
                className="w-24 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-1.5 text-xs text-[var(--text-primary)]"
              />
            </div>
            {drugs.length > 0 && (
              <label className="flex items-center gap-2 text-xs text-[var(--text-secondary)]">
                <input
                  type="checkbox"
                  checked={deductStock}
                  onChange={(e) => setDeductStock(e.target.checked)}
                />
                خصم عبوة واحدة من المخزون تلقائياً
              </label>
            )}
            <button
              type="submit"
              className="w-full rounded-xl bg-teal-600 px-4 py-2.5 text-xs font-bold text-white hover:bg-teal-700"
            >
              تسجيل الصرف
            </button>
          </form>

          <div className="space-y-3 lg:col-span-7">
            {dispenses.length === 0 ? (
              <div className="rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-10 text-center text-xs text-[var(--text-muted)]">
                سجل صرف الجرعات فارغ حالياً.
              </div>
            ) : (
              <div className="divide-y divide-[var(--border-subtle)] rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
                {dispenses.map((r) => {
                  const waText = encodeURIComponent(
                    `تعليمات صرف الدواء — الصيدلي\nالمريض: ${r.patientName}\nالدواء: ${r.drugName}\nالجرعة: ${r.dosageInstruction}\nالمدة: ${r.durationDays} أيام`
                  );
                  return (
                    <div
                      key={r.id}
                      className="flex flex-wrap items-center justify-between gap-3 p-4"
                    >
                      <div className="space-y-1">
                        <div className="text-xs font-bold text-[var(--text-primary)]">
                          {r.patientName} · {r.drugName}
                        </div>
                        <div className="text-[11px] text-[var(--text-muted)]">
                          {r.dosageInstruction} · {r.durationDays} أيام ·{' '}
                          {r.dispensedAt}
                        </div>
                      </div>
                      <div className="flex items-center gap-2">
                        <a
                          href={`https://wa.me/?text=${waText}`}
                          target="_blank"
                          rel="noopener noreferrer"
                          className="inline-flex items-center gap-1 rounded-lg border border-[var(--border-subtle)] px-2.5 py-1.5 text-xs font-semibold text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
                        >
                          <MessageCircle className="h-3.5 w-3.5" />
                          واتساب
                        </a>
                        <button
                          type="button"
                          aria-label="حذف السجل"
                          onClick={() =>
                            setDispenses((prev) =>
                              prev.filter((row) => row.id !== r.id)
                            )
                          }
                          className="inline-flex h-8 w-8 items-center justify-center rounded-lg text-[var(--text-muted)] hover:text-[var(--status-danger)]"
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
        </div>
      )}
    </div>
  );
};
