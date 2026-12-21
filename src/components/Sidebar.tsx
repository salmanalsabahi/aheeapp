import React from 'react';
import {
  CalendarDays,
  FileText,
  LayoutDashboard,
  Lock,
  Moon,
  Plus,
  Settings,
  ShieldCheck,
  Sun,
  Wallet,
} from 'lucide-react';
import type { AppView } from '../types/document';
import { PWAInstallButton } from './PWAInstallButton';

interface SidebarProps {
  activeView: AppView;
  urgentCount: number;
  theme: 'light' | 'dark';
  hasPin: boolean;
  onSelectView: (view: AppView) => void;
  onToggleTheme: () => void;
  onAddNew: () => void;
  onLockNow: () => void;
  onToast: (message: string) => void;
}

const NAV_ITEMS: {
  id: AppView;
  label: string;
  subtitle: string;
  shortLabel: string;
  icon: React.ComponentType<{ className?: string }>;
}[] = [
  {
    id: 'overview',
    label: 'الرئيسية والملخص',
    subtitle: 'ما يحتاج تجديد الآن وحاسبة الادخار',
    shortLabel: 'الرئيسية',
    icon: LayoutDashboard,
  },
  {
    id: 'documents',
    label: 'كل الوثائق',
    subtitle: 'البحث، الفلترة، وتفاصيل كل وثيقة',
    shortLabel: 'وثائقي',
    icon: FileText,
  },
  {
    id: 'calendar',
    label: 'التقويم الشهري',
    subtitle: 'مواعيد الانتهاء بالميلادي والهجري',
    shortLabel: 'التقويم',
    icon: CalendarDays,
  },
  {
    id: 'financial',
    label: 'حاسبة المصاريف',
    subtitle: 'كم تدخر شهرياً لتجديدات السنة',
    shortLabel: 'المصاريف',
    icon: Wallet,
  },
  {
    id: 'readiness',
    label: 'الجاهزية والطوارئ',
    subtitle: 'تقييم وضع بنودك وبطاقة الطوارئ',
    shortLabel: 'الطوارئ',
    icon: ShieldCheck,
  },
  {
    id: 'settings',
    label: 'الإعدادات والنسخ',
    subtitle: 'العملة، القفل، والنسخ الاحتياطي',
    shortLabel: 'الإعدادات',
    icon: Settings,
  },
];

export const Sidebar: React.FC<SidebarProps> = ({
  activeView,
  urgentCount,
  theme,
  hasPin,
  onSelectView,
  onToggleTheme,
  onAddNew,
  onLockNow,
  onToast,
}) => {
  return (
    <>
      {/* Desktop Right Sidebar (RTL) */}
      <aside className="no-print hidden w-68 shrink-0 flex-col border-l border-[var(--border-subtle)] bg-[var(--bg-surface)] lg:flex">
        <div className="flex h-full flex-col justify-between p-4">
          <div className="space-y-5">
            {/* Brand Header */}
            <div className="flex items-center justify-between px-2 pt-1">
              <div className="flex items-center gap-2.5">
                <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-[var(--accent-primary)] text-white">
                  <ShieldCheck className="h-5 w-5" />
                </div>
                <div>
                  <div className="text-base font-bold leading-tight text-[var(--text-primary)]">
                    وثائقي
                  </div>
                  <div className="text-xs text-[var(--text-muted)]">
                    منبه الوثائق ومصاريف التجديد
                  </div>
                </div>
              </div>
            </div>

            {/* Primary Add Button */}
            <button
              type="button"
              onClick={onAddNew}
              className="flex w-full items-center justify-center gap-2 rounded-xl bg-[var(--accent-primary)] px-4 py-3 text-xs font-bold text-white transition-colors hover:bg-[var(--accent-primary-hover)]"
            >
              <Plus className="h-4 w-4" />
              إضافة وثيقة أو التزام جديد
            </button>

            {/* Navigation */}
            <nav className="space-y-1.5">
              {NAV_ITEMS.map((item) => {
                const Icon = item.icon;
                const active = activeView === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => onSelectView(item.id)}
                    className={`flex w-full items-center justify-between rounded-xl px-3 py-2.5 text-right transition-colors ${
                      active
                        ? 'bg-[var(--accent-primary-soft)] text-[var(--accent-primary)]'
                        : 'text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] hover:text-[var(--text-primary)]'
                    }`}
                  >
                    <span className="flex items-center gap-2.5">
                      <Icon className="h-4 w-4 shrink-0" />
                      <span>
                        <span className="block text-xs font-bold">
                          {item.label}
                        </span>
                        <span className="block text-[11px] text-[var(--text-muted)]">
                          {item.subtitle}
                        </span>
                      </span>
                    </span>
                    {item.id === 'overview' && urgentCount > 0 && (
                      <span className="tabular-nums text-xs font-bold text-[var(--status-danger)]">
                        {urgentCount}
                      </span>
                    )}
                  </button>
                );
              })}
            </nav>
          </div>

          {/* Bottom Controls */}
          <div className="space-y-2 border-t border-[var(--border-subtle)] pt-4">
            <PWAInstallButton variant="compact" onToast={onToast} />

            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={onToggleTheme}
                className="flex flex-1 items-center justify-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-2 text-xs font-semibold text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
              >
                {theme === 'dark' ? (
                  <>
                    <Sun className="h-3.5 w-3.5" />
                    الوضع النهاري
                  </>
                ) : (
                  <>
                    <Moon className="h-3.5 w-3.5" />
                    الوضع الليلي
                  </>
                )}
              </button>

              {hasPin && (
                <button
                  type="button"
                  onClick={onLockNow}
                  title="قفل التطبيق الآن"
                  className="inline-flex h-9 w-9 items-center justify-center rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-subtle)] text-[var(--text-secondary)] hover:text-[var(--accent-primary)]"
                >
                  <Lock className="h-3.5 w-3.5" />
                </button>
              )}
            </div>
          </div>
        </div>
      </aside>

      {/* Mobile Top Bar */}
      <header className="no-print sticky top-0 z-30 flex items-center justify-between border-b border-[var(--border-subtle)] bg-[var(--bg-surface)]/95 px-4 py-3 backdrop-blur-sm lg:hidden">
        <div className="flex items-center gap-2">
          <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-[var(--accent-primary)] text-white">
            <ShieldCheck className="h-4 w-4" />
          </div>
          <span className="text-base font-bold text-[var(--text-primary)]">وثائقي</span>
        </div>

        <div className="flex items-center gap-1.5">
          {hasPin && (
            <button
              type="button"
              onClick={onLockNow}
              aria-label="قفل التطبيق"
              className="inline-flex h-8 w-8 items-center justify-center rounded-lg border border-[var(--border-subtle)] text-[var(--text-secondary)]"
            >
              <Lock className="h-4 w-4" />
            </button>
          )}
          <button
            type="button"
            onClick={onToggleTheme}
            aria-label="تبديل المظهر"
            className="inline-flex h-8 w-8 items-center justify-center rounded-lg border border-[var(--border-subtle)] text-[var(--text-secondary)]"
          >
            {theme === 'dark' ? <Sun className="h-4 w-4" /> : <Moon className="h-4 w-4" />}
          </button>
          <button
            type="button"
            onClick={onAddNew}
            className="inline-flex items-center gap-1 rounded-lg bg-[var(--accent-primary)] px-3 py-1.5 text-xs font-semibold text-white"
          >
            <Plus className="h-3.5 w-3.5" />
            جديد
          </button>
        </div>
      </header>

      {/* Mobile Bottom Navigation */}
      <nav className="no-print fixed inset-x-0 bottom-0 z-30 grid grid-cols-6 border-t border-[var(--border-subtle)] bg-[var(--bg-surface)]/95 px-1 py-1.5 backdrop-blur-sm lg:hidden">
        {NAV_ITEMS.map((item) => {
          const Icon = item.icon;
          const active = activeView === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => onSelectView(item.id)}
              className={`flex flex-col items-center justify-center gap-0.5 rounded-lg py-1 text-[10px] font-semibold ${
                active
                  ? 'text-[var(--accent-primary)]'
                  : 'text-[var(--text-muted)]'
              }`}
            >
              <Icon className="h-4 w-4" />
              <span className="truncate">{item.shortLabel}</span>
            </button>
          );
        })}
      </nav>
    </>
  );
};
