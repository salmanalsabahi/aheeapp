export type AppWorkspace =
  | 'documents'
  | 'doctor'
  | 'time_management'
  | 'pharmacist';

export interface WorkspaceDefinition {
  id: AppWorkspace;
  title: string;
  shortTitle: string;
  subtitle: string;
  accentColor: string;
}

/**
 * Extensible registry of workspaces under a single user account.
 * New professions or modules can be appended here seamlessly.
 */
export const WORKSPACE_REGISTRY: WorkspaceDefinition[] = [
  {
    id: 'documents',
    title: 'وثائقي',
    shortTitle: 'وثائقي',
    subtitle: 'الوثائق الرسمية، المصاريف، الطوارئ، والتقويم',
    accentColor: '#0f5132',
  },
  {
    id: 'doctor',
    title: 'الدكتور والعيادة',
    shortTitle: 'الدكتور',
    subtitle: 'إدارة المرضى، الخطط العلاجية، والتنبيهات الطبية',
    accentColor: '#0284c7',
  },
  {
    id: 'time_management',
    title: 'إدارة الوقت',
    shortTitle: 'إدارة الوقت',
    subtitle: 'مؤقت التركيز، مهام اليوم، وجدول المواعيد',
    accentColor: '#4f46e5',
  },
  {
    id: 'pharmacist',
    title: 'الصيدلي',
    shortTitle: 'الصيدلي',
    subtitle: 'المخزون الدوائي، تواريخ الصلاحية، وصرف الجرعات',
    accentColor: '#0d9488',
  },
];

export function getWorkspaceMeta(id: AppWorkspace): WorkspaceDefinition {
  return (
    WORKSPACE_REGISTRY.find((w) => w.id === id) ?? WORKSPACE_REGISTRY[0]
  );
}
