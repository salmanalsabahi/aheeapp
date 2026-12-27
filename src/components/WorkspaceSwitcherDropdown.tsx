import React, { useEffect, useRef, useState } from 'react';
import {
  Check,
  ChevronDown,
  Pill,
  ShieldCheck,
  Stethoscope,
  Timer,
} from 'lucide-react';
import {
  WORKSPACE_REGISTRY,
  getWorkspaceMeta,
  type AppWorkspace,
} from '../types/workspace';

interface WorkspaceSwitcherDropdownProps {
  activeWorkspace: AppWorkspace;
  onSelectWorkspace: (workspace: AppWorkspace) => void;
}

export function WorkspaceIcon({
  workspace,
  className = 'h-4 w-4',
}: {
  workspace: AppWorkspace;
  className?: string;
}) {
  switch (workspace) {
    case 'doctor':
      return <Stethoscope className={className} />;
    case 'time_management':
      return <Timer className={className} />;
    case 'pharmacist':
      return <Pill className={className} />;
    case 'documents':
    default:
      return <ShieldCheck className={className} />;
  }
}

export const WorkspaceSwitcherDropdown: React.FC<
  WorkspaceSwitcherDropdownProps
> = ({ activeWorkspace, onSelectWorkspace }) => {
  const [open, setOpen] = useState(false);
  const containerRef = useRef<HTMLDivElement | null>(null);
  const current = getWorkspaceMeta(activeWorkspace);

  useEffect(() => {
    if (!open) return;
    const handleOutside = (e: MouseEvent) => {
      if (
        containerRef.current &&
        !containerRef.current.contains(e.target as Node)
      ) {
        setOpen(false);
      }
    };
    const handleEscape = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setOpen(false);
    };
    document.addEventListener('mousedown', handleOutside);
    document.addEventListener('keydown', handleEscape);
    return () => {
      document.removeEventListener('mousedown', handleOutside);
      document.removeEventListener('keydown', handleEscape);
    };
  }, [open]);

  return (
    <div ref={containerRef} className="relative">
      <button
        type="button"
        onClick={() => setOpen((v) => !v)}
        aria-expanded={open}
        aria-haspopup="menu"
        className="flex items-center gap-2 whitespace-nowrap shrink-0 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-subtle)] px-3 py-1.5 text-xs font-bold text-[var(--text-primary)] transition-colors hover:border-[var(--border-strong)] hover:bg-[var(--bg-surface)]"
      >
        <span
          className="flex h-6 w-6 items-center justify-center rounded-lg text-white"
          style={{ backgroundColor: current.accentColor }}
        >
          <WorkspaceIcon workspace={current.id} className="h-3.5 w-3.5" />
        </span>
        <span>{current.title}</span>
        <ChevronDown
          className={`h-3.5 w-3.5 text-[var(--text-muted)] transition-transform duration-150 ${
            open ? 'rotate-180' : ''
          }`}
        />
      </button>

      {open && (
        <div
          role="menu"
          className="absolute right-0 top-full z-50 mt-2 w-72 rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-1.5 shadow-xl"
        >
          <div className="px-2.5 py-1.5 text-[11px] font-semibold text-[var(--text-muted)]">
            التبديل السريع من حسابك الموحّد
          </div>

          <div className="space-y-1">
            {WORKSPACE_REGISTRY.map((item) => {
              const selected = item.id === activeWorkspace;
              return (
                <button
                  key={item.id}
                  type="button"
                  role="menuitemradio"
                  aria-checked={selected}
                  onClick={() => {
                    onSelectWorkspace(item.id);
                    setOpen(false);
                  }}
                  className={`flex w-full items-center gap-2.5 rounded-xl px-2.5 py-2 text-right transition-colors ${
                    selected
                      ? 'bg-[var(--bg-subtle)] text-[var(--text-primary)]'
                      : 'text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] hover:text-[var(--text-primary)]'
                  }`}
                >
                  <span
                    className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg text-white"
                    style={{ backgroundColor: item.accentColor }}
                  >
                    <WorkspaceIcon workspace={item.id} className="h-4 w-4" />
                  </span>
                  <span className="min-w-0 flex-1">
                    <span className="block text-xs font-bold text-[var(--text-primary)]">
                      {item.title}
                    </span>
                    <span className="block truncate text-[11px] text-[var(--text-muted)]">
                      {item.subtitle}
                    </span>
                  </span>
                  {selected && (
                    <Check
                      className="h-4 w-4 shrink-0"
                      style={{ color: item.accentColor }}
                    />
                  )}
                </button>
              );
            })}
          </div>

          <div className="mt-1.5 border-t border-[var(--border-subtle)] px-2.5 py-1.5 text-[11px] text-[var(--text-muted)]">
            هيكل متعدد المساحات · قابل لإضافة أي تخصصات أخرى لاحقاً
          </div>
        </div>
      )}
    </div>
  );
};
