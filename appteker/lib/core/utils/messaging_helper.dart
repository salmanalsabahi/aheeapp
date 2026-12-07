import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:aheeapp/core/providers/usecase_providers.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';

class MessagingHelper {
  static Future<void> sendWhatsAppForTreatment(
    BuildContext context,
    WidgetRef ref,
    Treatment treatment,
  ) async {
    final patient = await _getPatientForTreatment(ref, treatment);
    if (patient == null || patient.phone == null || patient.phone!.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('رقم المريض غير متوفر.')));
      }
      return;
    }

    final message = Uri.encodeComponent(
      "مرحباً ${patient.fullName}، نذكرك بأن خطتك العلاجية لعلاج ${treatment.name} تنتهي قريباً، يرجى مراجعة عياده الدكتور عاهد .",
    );
    String formattedPhone = patient.phone!.replaceAll(RegExp(r'[^\d+]'), '');

    final url = Uri.parse(
      "whatsapp://send?phone=$formattedPhone&text=$message",
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      final webUrl = Uri.parse("https://wa.me/$formattedPhone?text=$message");
      if (await canLaunchUrl(webUrl)) {
        await launchUrl(webUrl, mode: LaunchMode.externalApplication);
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('تعذر فتح واتساب، يرجى التأكد من تثبيت التطبيق.'),
            ),
          );
        }
      }
    }
  }

  static Future<void> sendSMSForTreatment(
    BuildContext context,
    WidgetRef ref,
    Treatment treatment,
  ) async {
    final patient = await _getPatientForTreatment(ref, treatment);
    if (patient == null || patient.phone == null || patient.phone!.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('رقم المريض غير متوفر.')));
      }
      return;
    }

    final message = Uri.encodeComponent(
      "مرحباً ${patient.fullName}، نذكرك بأن خطتك العلاجية لعلاج ${treatment.name} تنتهي قريباً، يرجى مراجعة العيادة.",
    );
    final url = Uri.parse("sms:${patient.phone}?body=$message");
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر فتح تطبيق الرسائل.')),
        );
      }
    }
  }

  static Future<Patient?> _getPatientForTreatment(
    WidgetRef ref,
    Treatment treatment,
  ) async {
    try {
      final planUseCases = ref.read(treatmentPlanUseCasesProvider);
      final patientUseCases = ref.read(patientUseCasesProvider);
      final plan = await planUseCases.getPlanById(treatment.planId);
      if (plan != null) {
        return await patientUseCases.getPatientById(plan.patientId);
      }
    } catch (e) {
      return null;
    }
    return null;
  }
}
