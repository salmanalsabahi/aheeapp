import 'package:flutter/material.dart';
import 'package:aheeapp/core/theme/app_colors.dart';

enum AppWorkspace {
  documents,
  doctor,
  timeManagement,
  pharmacist,
  merchant;

  String get id => switch (this) {
        AppWorkspace.documents => 'documents',
        AppWorkspace.doctor => 'doctor',
        AppWorkspace.timeManagement => 'time_management',
        AppWorkspace.pharmacist => 'pharmacist',
        AppWorkspace.merchant => 'merchant',
      };

  static AppWorkspace fromId(String? raw) {
    return switch (raw) {
      'doctor' => AppWorkspace.doctor,
      'time_management' => AppWorkspace.timeManagement,
      'pharmacist' => AppWorkspace.pharmacist,
      'merchant' => AppWorkspace.merchant,
      _ => AppWorkspace.documents,
    };
  }
}

class WorkspaceDescriptor {
  final AppWorkspace workspace;
  final String title;
  final String shortTitle;
  final String subtitle;
  final IconData icon;
  final Color accentColor;

  const WorkspaceDescriptor({
    required this.workspace,
    required this.title,
    required this.shortTitle,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
  });
}

/// Extensible registry of user workspaces so additional professions/modes can
/// be plugged in cleanly under a single user account.
class WorkspaceRegistry {
  static const List<WorkspaceDescriptor> all = [
    WorkspaceDescriptor(
      workspace: AppWorkspace.documents,
      title: 'وثائقي',
      shortTitle: 'وثائقي',
      subtitle: 'الوثائق الرسمية، المصاريف، الطوارئ، والتقويم',
      icon: Icons.verified_user_rounded,
      accentColor: Color(0xFF0F5132),
    ),
    WorkspaceDescriptor(
      workspace: AppWorkspace.doctor,
      title: 'الدكتور والعيادة',
      shortTitle: 'الدكتور',
      subtitle: 'إدارة المرضى، الخطط العلاجية، والتنبيهات الطبية',
      icon: Icons.local_hospital_rounded,
      accentColor: AppColors.primary,
    ),
    WorkspaceDescriptor(
      workspace: AppWorkspace.timeManagement,
      title: 'إدارة الوقت',
      shortTitle: 'إدارة الوقت',
      subtitle: 'مؤقت التركيز، مهام اليوم، وجدول المواعيد',
      icon: Icons.timer_rounded,
      accentColor: Color(0xFF4F46E5),
    ),
    WorkspaceDescriptor(
      workspace: AppWorkspace.pharmacist,
      title: 'الصيدلي ومندوب التوزيع',
      shortTitle: 'الصيدلي',
      subtitle: 'المخزون، الصرف، وجرد مندوب التوزيع للصيدليات',
      icon: Icons.medication_rounded,
      accentColor: Color(0xFF0D9488),
    ),
    WorkspaceDescriptor(
      workspace: AppWorkspace.merchant,
      title: 'التاجر والمبيعات',
      shortTitle: 'التاجر',
      subtitle: 'الفواتير، المخزون، دفتر الديون (لنا/علينا)، والأرباح',
      icon: Icons.storefront_rounded,
      accentColor: Color(0xFFD97706),
    ),
  ];

  static WorkspaceDescriptor of(AppWorkspace workspace) {
    return all.firstWhere(
      (item) => item.workspace == workspace,
      orElse: () => all.first,
    );
  }
}
