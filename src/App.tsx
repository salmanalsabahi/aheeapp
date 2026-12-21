import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { WifiOff } from 'lucide-react';
import { CalendarSyncModal } from './components/CalendarSyncModal';
import { CalendarView } from './components/CalendarView';
import { DocumentDetailDrawer } from './components/DocumentDetailDrawer';
import { DocumentFormModal } from './components/DocumentFormModal';
import {
  DocumentsView,
  type DocumentStatusFilter,
} from './components/DocumentsView';
import { FinancialView } from './components/FinancialView';
import { OverviewView } from './components/OverviewView';
import { PinLockScreen } from './components/PinLockScreen';
import { ReadinessView } from './components/ReadinessView';
import { RenewModal } from './components/RenewModal';
import { SettingsView } from './components/SettingsView';
import { Sidebar } from './components/Sidebar';
import { useDocuments } from './hooks/useDocuments';
import { usePinLock } from './hooks/usePinLock';
import { useOnlineStatus } from './hooks/usePWAInstall';
import type {
  AppView,
  ComputedDocument,
  DocumentItem,
} from './types/document';

const THEME_STORAGE_KEY = 'wathaiqi:theme';

function loadInitialTheme(): 'light' | 'dark' {
  try {
    const saved = localStorage.getItem(THEME_STORAGE_KEY);
    if (saved === 'dark' || saved === 'light') return saved;
  } catch {
    // Ignore storage read errors
  }
  return 'light';
}

export function App() {
  const {
    documents,
    settings,
    holders,
    addDocument,
    updateDocument,
    deleteDocument,
    renewDocument,
    toggleChecklistItem,
    addChecklistItem,
    removeChecklistItem,
    updateAttachment,
    updateSettings,
    exportBackupJSON,
    importBackupJSON,
    loadSampleData,
    clearAllDocuments,
  } = useDocuments();

  const { hasPin, isLocked, setPin, verifyAndUnlock, removePin, lockNow } =
    usePinLock();
  const isOnline = useOnlineStatus();

  const [activeView, setActiveView] = useState<AppView>('overview');
  const [documentsStatusFilter, setDocumentsStatusFilter] =
    useState<DocumentStatusFilter>('all');
  const [theme, setTheme] = useState<'light' | 'dark'>(loadInitialTheme);

  const [selectedDocId, setSelectedDocId] = useState<string | null>(null);
  const [showFormModal, setShowFormModal] = useState(false);
  const [editingDoc, setEditingDoc] = useState<DocumentItem | null>(null);
  const [renewingDoc, setRenewingDoc] = useState<ComputedDocument | null>(null);
  const [showCalendarSync, setShowCalendarSync] = useState(false);
  const [toast, setToast] = useState<string | null>(null);

  useEffect(() => {
    document.documentElement.classList.toggle('dark', theme === 'dark');
    try {
      localStorage.setItem(THEME_STORAGE_KEY, theme);
    } catch {
      // Ignore
    }
  }, [theme]);

  const showToast = useCallback((message: string) => {
    setToast(message);
  }, []);

  useEffect(() => {
    if (!toast) return;
    const timer = window.setTimeout(() => setToast(null), 3400);
    return () => window.clearTimeout(timer);
  }, [toast]);

  const selectedDoc = useMemo(() => {
    if (!selectedDocId) return null;
    return documents.find((d) => d.id === selectedDocId) ?? null;
  }, [documents, selectedDocId]);

  const urgentCount = useMemo(
    () =>
      documents.filter((d) => d.status === 'expired' || d.status === 'urgent')
        .length,
    [documents]
  );

  const handleOpenAdd = () => {
    setEditingDoc(null);
    setShowFormModal(true);
  };

  const handleOpenEdit = (doc: ComputedDocument) => {
    setSelectedDocId(null);
    setEditingDoc(doc);
    setShowFormModal(true);
  };

  const handleSaveDocument = (
    payload: Omit<DocumentItem, 'id' | 'createdAt' | 'updatedAt' | 'history'>,
    editId?: string
  ) => {
    if (editId) {
      updateDocument(editId, payload);
      showToast('تم حفظ التعديلات بنجاح.');
    } else {
      addDocument(payload);
      showToast('تمت إضافة الوثيقة بنجاح.');
    }
    setShowFormModal(false);
    setEditingDoc(null);
  };

  const handleConfirmRenew = (
    id: string,
    newExpiry: string,
    actualCost: number,
    note?: string,
    resetChecklist?: boolean
  ) => {
    renewDocument(id, newExpiry, actualCost, note, resetChecklist);
    setRenewingDoc(null);
    showToast('تم تسجيل التجديد وتحديث تاريخ الانتهاء.');
  };

  const handleDeleteDocument = (id: string) => {
    deleteDocument(id);
    setSelectedDocId(null);
    showToast('تم حذف الوثيقة من السجل.');
  };

  if (isLocked) {
    return <PinLockScreen onVerify={verifyAndUnlock} />;
  }

  return (
    <div className="min-h-screen bg-[var(--bg-canvas)] text-[var(--text-primary)] lg:flex">
      <Sidebar
        activeView={activeView}
        urgentCount={urgentCount}
        theme={theme}
        hasPin={hasPin}
        onSelectView={(view) => {
          if (view === 'documents') setDocumentsStatusFilter('all');
          setActiveView(view);
        }}
        onToggleTheme={() => setTheme((t) => (t === 'dark' ? 'light' : 'dark'))}
        onAddNew={handleOpenAdd}
        onLockNow={lockNow}
        onToast={showToast}
      />

      <main className="flex-1 pb-20 lg:pb-10">
        {!isOnline && (
          <div className="no-print flex items-center justify-center gap-2 border-b border-[var(--border-subtle)] bg-[var(--status-warning-soft)] px-4 py-2 text-xs font-semibold text-[var(--text-primary)]">
            <WifiOff className="h-3.5 w-3.5 text-[var(--status-warning)]" />
            أنت تعمل حاليًا دون اتصال بالإنترنت — جميع وثائقك محفوظة محليًا وتعمل بشكل طبيعي.
          </div>
        )}

        <div className="mx-auto max-w-6xl px-4 py-6 sm:px-6 lg:px-8">
          {activeView === 'overview' && (
            <OverviewView
              documents={documents}
              settings={settings}
              onAddNew={handleOpenAdd}
              onOpenDetail={(doc) => setSelectedDocId(doc.id)}
              onQuickRenew={(doc) => setRenewingDoc(doc)}
              onOpenCalendarSync={() => setShowCalendarSync(true)}
              onNavigate={setActiveView}
              onOpenDocumentsFilter={(filter) => {
                setDocumentsStatusFilter(filter);
                setActiveView('documents');
              }}
              onToast={showToast}
            />
          )}

          {activeView === 'documents' && (
            <DocumentsView
              documents={documents}
              holders={holders}
              settings={settings}
              statusFilter={documentsStatusFilter}
              onStatusFilterChange={setDocumentsStatusFilter}
              onAddNew={handleOpenAdd}
              onOpenDetail={(doc) => setSelectedDocId(doc.id)}
              onQuickRenew={(doc) => setRenewingDoc(doc)}
            />
          )}

          {activeView === 'readiness' && (
            <ReadinessView
              documents={documents}
              settings={settings}
              onOpenDetail={(doc) => setSelectedDocId(doc.id)}
              onAddNew={handleOpenAdd}
              onToast={showToast}
            />
          )}

          {activeView === 'calendar' && (
            <CalendarView
              documents={documents}
              settings={settings}
              onOpenDetail={(doc) => setSelectedDocId(doc.id)}
              onOpenCalendarSync={() => setShowCalendarSync(true)}
            />
          )}

          {activeView === 'financial' && (
            <FinancialView
              documents={documents}
              settings={settings}
              onOpenDetail={(doc) => setSelectedDocId(doc.id)}
              onOpenDocuments={() => {
                setDocumentsStatusFilter('all');
                setActiveView('documents');
              }}
            />
          )}

          {activeView === 'settings' && (
            <SettingsView
              settings={settings}
              documentsCount={documents.length}
              hasPin={hasPin}
              onUpdateSettings={updateSettings}
              onSetPin={setPin}
              onRemovePin={removePin}
              onLockNow={lockNow}
              onExportJSON={exportBackupJSON}
              onImportJSON={importBackupJSON}
              onOpenCalendarSync={() => setShowCalendarSync(true)}
              onLoadSampleData={loadSampleData}
              onClearAll={clearAllDocuments}
              onToast={showToast}
            />
          )}
        </div>
      </main>

      {/* Modals & Drawer */}
      {showFormModal && (
        <DocumentFormModal
          initialDoc={editingDoc}
          settings={settings}
          existingHolders={holders}
          onClose={() => {
            setShowFormModal(false);
            setEditingDoc(null);
          }}
          onSave={handleSaveDocument}
          onToast={showToast}
        />
      )}

      {selectedDoc && (
        <DocumentDetailDrawer
          doc={selectedDoc}
          settings={settings}
          onClose={() => setSelectedDocId(null)}
          onEdit={handleOpenEdit}
          onRenew={(doc) => {
            setSelectedDocId(null);
            setRenewingDoc(doc);
          }}
          onDelete={handleDeleteDocument}
          onToggleChecklist={toggleChecklistItem}
          onAddChecklist={addChecklistItem}
          onRemoveChecklist={removeChecklistItem}
          onUpdateAttachment={updateAttachment}
          onToast={showToast}
        />
      )}

      {renewingDoc && (
        <RenewModal
          doc={renewingDoc}
          settings={settings}
          onClose={() => setRenewingDoc(null)}
          onConfirm={handleConfirmRenew}
        />
      )}

      {showCalendarSync && (
        <CalendarSyncModal
          documents={documents}
          holders={holders}
          settings={settings}
          onClose={() => setShowCalendarSync(false)}
          onToast={showToast}
        />
      )}

      {/* Toast Notification */}
      {toast && (
        <div className="no-print fixed bottom-20 left-1/2 z-50 -translate-x-1/2 rounded-xl border border-[var(--border-strong)] bg-[var(--text-primary)] px-4 py-2.5 text-xs font-semibold text-[var(--bg-surface)] shadow-lg lg:bottom-6">
          {toast}
        </div>
      )}
    </div>
  );
}

export default App;
