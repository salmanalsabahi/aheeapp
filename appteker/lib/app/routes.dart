import 'package:flutter/material.dart';
import 'package:aheeapp/features/auth/presentation/screens/auth_gate_screen.dart';
import 'package:aheeapp/features/patients/presentation/screens/patient_details_screen.dart';
import 'package:aheeapp/features/patients/presentation/screens/add_edit_patient_screen.dart';
import 'package:aheeapp/features/treatment_plans/presentation/screens/add_edit_treatment_plan_screen.dart';
import 'package:aheeapp/features/treatments/presentation/screens/treatment_details_screen.dart';
import 'package:aheeapp/features/treatments/presentation/screens/add_edit_treatment_screen.dart';
import 'package:aheeapp/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:aheeapp/features/settings/presentation/screens/settings_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_document_details_screen.dart';

class AppRoutes {
  // Entry gate routing to AuthScreen, Doctor MainLayout, or Client Wathaiqi layout
  static const String home = '/';
  
  // Patient Routes
  static const String patientDetails = '/patient-details';
  static const String addEditPatient = '/add-edit-patient';
  
  // Treatment Plan Routes
  static const String treatmentPlanDetails = '/treatment-plan-details';
  static const String addEditTreatmentPlan = '/add-edit-treatment-plan';
  
  // Treatment Routes
  static const String treatmentDetails = '/treatment-details';
  static const String addEditTreatment = '/add-edit-treatment';

  static const String notifications = '/notifications';
  static const String settings = '/settings';
  static const String wathaiqiDocumentDetails = '/wathaiqi-document-details';

  static Route<dynamic> generateRoute(RouteSettings routeSettings) {
    // Extracting arguments as a Map
    final args = routeSettings.arguments as Map<String, dynamic>?;

    switch (routeSettings.name) {
      case home:
        return MaterialPageRoute(
          builder: (_) => const AuthGateScreen(),
        );

      case patientDetails:
        final patientId = args?['patientId'] as String?;
        return MaterialPageRoute(
          builder: (_) => PatientDetailsScreen(patientId: patientId!),
        );

      case notifications:
        return MaterialPageRoute(builder: (_) => const NotificationsScreen());
      case settings:
        return MaterialPageRoute(builder: (_) => const SettingsScreen());
      case addEditPatient:
        final patientId = args?['patientId'] as String?;
        return MaterialPageRoute(
          builder: (_) => AddEditPatientScreen(patientId: patientId),
        );

      case treatmentPlanDetails:
        final planId = args?['planId'] as String?;
        return MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Treatment Plan Details')),
            body: Center(child: Text('Plan ID: $planId')),
          ),
        );

      case addEditTreatmentPlan:
        final patientId = args?['patientId'] as String?;
        final planId = args?['planId'] as String?;
        return MaterialPageRoute(
          builder: (_) => AddEditTreatmentPlanScreen(patientId: patientId!, planId: planId),
        );

      case treatmentDetails:
        final treatmentId = args?['treatmentId'] as String?;
        return MaterialPageRoute(
          builder: (_) => TreatmentDetailsScreen(treatmentId: treatmentId!),
        );

      case addEditTreatment:
        final planId = args?['planId'] as String?;
        final treatmentId = args?['treatmentId'] as String?;
        return MaterialPageRoute(
          builder: (_) => AddEditTreatmentScreen(planId: planId!, treatmentId: treatmentId),
        );

      case wathaiqiDocumentDetails:
        final documentId = args?['documentId'] as String?;
        return MaterialPageRoute(
          builder: (_) => WathaiqiDocumentDetailsScreen(documentId: documentId ?? ''),
        );

      default:
        return MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Error')),
            body: Center(
              child: Text('No route defined for ${routeSettings.name}'),
            ),
          ),
        );
    }
  }
}
