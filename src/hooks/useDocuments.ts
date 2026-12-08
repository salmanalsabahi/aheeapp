import { useCallback, useEffect, useMemo, useState } from 'react';
import { createSampleDocuments, DEFAULT_SETTINGS } from '../data/presets';
import type {
  AppSettings,
  ChecklistItem,
  ComputedDocument,
  DocumentAttachment,
  DocumentItem,
} from '../types/document';
import { computeDocument, getTodayISO } from '../utils/dates';

const STORAGE_DOCS_KEY = 'wathaiqi:documents:v1';
const STORAGE_SETTINGS_KEY = 'wathaiqi:settings:v1';

function createId(prefix = 'doc'): string {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return `${prefix}-${crypto.randomUUID().slice(0, 8)}`;
  }
  return `${prefix}-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 6)}`;
}

function loadInitialDocuments(): DocumentItem[] {
  try {
    const raw = localStorage.getItem(STORAGE_DOCS_KEY);
    if (!raw) {
      const sample = createSampleDocuments();
      localStorage.setItem(STORAGE_DOCS_KEY, JSON.stringify(sample));
      return sample;
    }
    const parsed = JSON.parse(raw);
    if (Array.isArray(parsed) && parsed.length > 0) {
      const valid = parsed
        .filter(
          (item): item is DocumentItem =>
            Boolean(item) &&
            typeof item === 'object' &&
            typeof item.title === 'string' &&
            typeof item.expiryDate === 'string'
        )
        .map((item) => ({
          ...item,
          holder: typeof item.holder === 'string' && item.holder.trim() ? item.holder : 'شخصي',
          category: item.category || 'identity',
          reminderDays: typeof item.reminderDays === 'number' ? item.reminderDays : 30,
          estimatedCost: typeof item.estimatedCost === 'number' ? item.estimatedCost : 0,
          recurrence: item.recurrence || 'yearly',
          checklist: Array.isArray(item.checklist) ? item.checklist : [],
          history: Array.isArray(item.history) ? item.history : [],
        }));
      if (valid.length > 0) {
        return valid;
      }
    }
  } catch {
    // Fallback to sample documents
  }
  const sample = createSampleDocuments();
  try {
    localStorage.setItem(STORAGE_DOCS_KEY, JSON.stringify(sample));
  } catch {
    // Ignore
  }
  return sample;
}

function loadInitialSettings(): AppSettings {
  try {
    const raw = localStorage.getItem(STORAGE_SETTINGS_KEY);
    if (raw) {
      const parsed = JSON.parse(raw);
      return {
        ...DEFAULT_SETTINGS,
        ...parsed,
      };
    }
  } catch {
    // Fallback to default settings
  }
  return DEFAULT_SETTINGS;
}

export interface BackupPayload {
  version: 1;
  exportedAt: string;
  settings: AppSettings;
  documents: DocumentItem[];
}

export function useDocuments() {
  const [rawDocuments, setRawDocuments] = useState<DocumentItem[]>(loadInitialDocuments);
  const [settings, setSettings] = useState<AppSettings>(loadInitialSettings);

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_DOCS_KEY, JSON.stringify(rawDocuments));
    } catch {
      // Handle storage quota gracefully
    }
  }, [rawDocuments]);

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_SETTINGS_KEY, JSON.stringify(settings));
    } catch {
      // Ignore storage errors
    }
  }, [settings]);

  const documents = useMemo<ComputedDocument[]>(() => {
    return rawDocuments
      .map((doc) => computeDocument(doc, settings.urgentThresholdDays))
      .sort((a, b) => a.daysRemaining - b.daysRemaining);
  }, [rawDocuments, settings.urgentThresholdDays]);

  const holders = useMemo<string[]>(() => {
    const set = new Set<string>();
    for (const d of rawDocuments) {
      if (d.holder?.trim()) set.add(d.holder.trim());
    }
    return Array.from(set);
  }, [rawDocuments]);

  const addDocument = useCallback(
    (
      payload: Omit<
        DocumentItem,
        'id' | 'createdAt' | 'updatedAt' | 'history'
      >
    ) => {
      const today = getTodayISO();
      const newDoc: DocumentItem = {
        ...payload,
        id: createId('doc'),
        history: [],
        createdAt: today,
        updatedAt: today,
      };
      setRawDocuments((prev) => [newDoc, ...prev]);
      return newDoc.id;
    },
    []
  );

  const updateDocument = useCallback(
    (
      id: string,
      updates: Partial<Omit<DocumentItem, 'id' | 'createdAt'>>
    ) => {
      const today = getTodayISO();
      setRawDocuments((prev) =>
        prev.map((doc) =>
          doc.id === id ? { ...doc, ...updates, updatedAt: today } : doc
        )
      );
    },
    []
  );

  const deleteDocument = useCallback((id: string) => {
    setRawDocuments((prev) => prev.filter((doc) => doc.id !== id));
  }, []);

  const renewDocument = useCallback(
    (
      id: string,
      newExpiry: string,
      actualCost: number,
      note?: string,
      resetChecklist = true
    ) => {
      const today = getTodayISO();
      setRawDocuments((prev) =>
        prev.map((doc) => {
          if (doc.id !== id) return doc;
          const record = {
            id: createId('ren'),
            renewedAt: today,
            previousExpiry: doc.expiryDate,
            newExpiry,
            cost: actualCost,
            note: note?.trim() || undefined,
          };
          return {
            ...doc,
            expiryDate: newExpiry,
            estimatedCost: actualCost >= 0 ? actualCost : doc.estimatedCost,
            checklist: resetChecklist
              ? doc.checklist.map((item) => ({ ...item, done: false }))
              : doc.checklist,
            history: [record, ...doc.history],
            updatedAt: today,
          };
        })
      );
    },
    []
  );

  const toggleChecklistItem = useCallback((docId: string, itemId: string) => {
    const today = getTodayISO();
    setRawDocuments((prev) =>
      prev.map((doc) => {
        if (doc.id !== docId) return doc;
        return {
          ...doc,
          checklist: doc.checklist.map((item) =>
            item.id === itemId ? { ...item, done: !item.done } : item
          ),
          updatedAt: today,
        };
      })
    );
  }, []);

  const addChecklistItem = useCallback((docId: string, label: string) => {
    const clean = label.trim();
    if (!clean) return;
    const today = getTodayISO();
    const newItem: ChecklistItem = {
      id: createId('chk'),
      label: clean,
      done: false,
    };
    setRawDocuments((prev) =>
      prev.map((doc) =>
        doc.id === docId
          ? { ...doc, checklist: [...doc.checklist, newItem], updatedAt: today }
          : doc
      )
    );
  }, []);

  const removeChecklistItem = useCallback((docId: string, itemId: string) => {
    const today = getTodayISO();
    setRawDocuments((prev) =>
      prev.map((doc) =>
        doc.id === docId
          ? {
              ...doc,
              checklist: doc.checklist.filter((item) => item.id !== itemId),
              updatedAt: today,
            }
          : doc
      )
    );
  }, []);

  const updateAttachment = useCallback(
    (docId: string, attachment?: DocumentAttachment) => {
      const today = getTodayISO();
      setRawDocuments((prev) =>
        prev.map((doc) =>
          doc.id === docId ? { ...doc, attachment, updatedAt: today } : doc
        )
      );
    },
    []
  );

  const updateSettings = useCallback((patch: Partial<AppSettings>) => {
    setSettings((prev) => ({ ...prev, ...patch }));
  }, []);

  const exportBackupJSON = useCallback((): string => {
    const payload: BackupPayload = {
      version: 1,
      exportedAt: new Date().toISOString(),
      settings,
      documents: rawDocuments,
    };
    return JSON.stringify(payload, null, 2);
  }, [rawDocuments, settings]);

  const importBackupJSON = useCallback(
    (jsonText: string): { ok: boolean; count: number; error?: string } => {
      try {
        const parsed = JSON.parse(jsonText);
        const importedDocs: DocumentItem[] = Array.isArray(parsed)
          ? parsed
          : Array.isArray(parsed?.documents)
          ? parsed.documents
          : null;

        if (!importedDocs) {
          return { ok: false, count: 0, error: 'صيغة ملف النسخة الاحتياطية غير صالحة.' };
        }

        const sanitized = importedDocs.filter(
          (d) => d && typeof d.title === 'string' && typeof d.expiryDate === 'string'
        );

        setRawDocuments(sanitized);
        if (parsed?.settings && typeof parsed.settings === 'object') {
          setSettings((prev) => ({ ...prev, ...parsed.settings }));
        }
        return { ok: true, count: sanitized.length };
      } catch {
        return { ok: false, count: 0, error: 'تعذر قراءة ملف JSON. تأكد من سلامة الملف.' };
      }
    },
    []
  );

  const loadSampleData = useCallback(() => {
    setRawDocuments(createSampleDocuments());
  }, []);

  const clearAllDocuments = useCallback(() => {
    setRawDocuments([]);
  }, []);

  return {
    documents,
    rawDocuments,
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
  };
}
