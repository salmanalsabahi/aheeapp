export type DocumentCategory =
  | 'identity'
  | 'vehicle'
  | 'housing'
  | 'subscription'
  | 'work'
  | 'warranty'
  | 'health'
  | 'appointment'
  | 'education'
  | 'custom';

export type RecurrenceCycle =
  | 'none'
  | 'daily'
  | 'weekly'
  | 'monthly'
  | 'quarterly'
  | 'semiannual'
  | 'yearly'
  | 'two_years'
  | 'five_years'
  | 'ten_years';

export type DocumentStatus = 'expired' | 'urgent' | 'warning' | 'safe';

export type CurrencyCode = 'SAR' | 'YER' | 'AED' | 'KWD' | 'EGP' | 'JOD' | 'USD';

export type AppView =
  | 'overview'
  | 'documents'
  | 'readiness'
  | 'calendar'
  | 'financial'
  | 'settings';

export interface ChecklistItem {
  id: string;
  label: string;
  done: boolean;
}

export interface RenewalRecord {
  id: string;
  renewedAt: string; // YYYY-MM-DD
  previousExpiry: string; // YYYY-MM-DD
  newExpiry: string; // YYYY-MM-DD
  cost: number;
  note?: string;
}

export interface DocumentAttachment {
  name: string;
  mimeType: string;
  dataUrl: string;
  addedAt: string;
}

export interface DocumentItem {
  id: string;
  title: string;
  category: DocumentCategory;
  customCategoryLabel?: string;
  holder: string;
  documentNumber?: string;
  issuer?: string;
  expiryDate: string; // YYYY-MM-DD
  reminderTime?: string; // HH:mm
  reminderDays: number;
  estimatedCost: number;
  latePenalty?: number;
  renewalUrl?: string;
  recurrence: RecurrenceCycle;
  autoRenew?: boolean;
  notes?: string;
  attachment?: DocumentAttachment;
  checklist: ChecklistItem[];
  history: RenewalRecord[];
  createdAt: string;
  updatedAt: string;
}

export interface ComputedDocument extends DocumentItem {
  daysRemaining: number;
  status: DocumentStatus;
}

export interface AppSettings {
  currency: CurrencyCode;
  defaultReminderDays: number;
  urgentThresholdDays: number;
  showHijriDates: boolean;
}

export interface DocumentPreset {
  id: string;
  title: string;
  category: DocumentCategory;
  customCategoryLabel?: string;
  holder: string;
  issuer: string;
  reminderDays: number;
  reminderTime?: string;
  estimatedCost: number;
  latePenalty: number;
  renewalUrl?: string;
  recurrence: RecurrenceCycle;
  checklist: string[];
}
