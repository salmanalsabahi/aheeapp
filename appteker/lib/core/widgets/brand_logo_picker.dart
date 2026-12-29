import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'package:aheeapp/core/theme/app_colors.dart';

Uint8List? tryDecodeLogoBase64(String raw) {
  final cleaned = raw.trim();
  if (cleaned.isEmpty) return null;
  try {
    return base64Decode(cleaned);
  } catch (_) {
    return null;
  }
}

Future<String?> pickBrandLogoBase64(BuildContext context) async {
  try {
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files.isEmpty) return null;
    final bytes = await files.first.readAsBytes();
    if (bytes.lengthInBytes > 350 * 1024) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'يرجى اختيار صورة شعار أصغر من 350 كيلوبايت لضمان سرعة إنشاء فواتير PDF.',
            ),
            backgroundColor: AppColors.statusWarning,
          ),
        );
      }
      return null;
    }
    return base64Encode(bytes);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر قراءة ملف الشعار المختار.')),
      );
    }
    return null;
  }
}

class BrandLogoAvatar extends StatelessWidget {
  final String logoBase64;
  final IconData fallbackIcon;
  final Color accentColor;
  final double size;
  final double borderRadius;

  const BrandLogoAvatar({
    super.key,
    required this.logoBase64,
    required this.fallbackIcon,
    required this.accentColor,
    this.size = 46,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final bytes = tryDecodeLogoBase64(logoBase64);
    if (bytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallback(),
        ),
      );
    }
    return _fallback();
  }

  Widget _fallback() {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Icon(
        fallbackIcon,
        color: accentColor,
        size: size * 0.54,
      ),
    );
  }
}

/// Renders either the user-uploaded stamp image or a crisp circular digital
/// seal bearing the business/clinic name for PDF invoices and prescriptions.
class DigitalStampBadge extends StatelessWidget {
  final String stampBase64;
  final String entityName;
  final Color accentColor;
  final double size;

  const DigitalStampBadge({
    super.key,
    required this.stampBase64,
    required this.entityName,
    this.accentColor = const Color(0xFF1D4ED8),
    this.size = 84,
  });

  @override
  Widget build(BuildContext context) {
    final bytes = tryDecodeLogoBase64(stampBase64);
    if (bytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => _vectorStamp(),
        ),
      );
    }
    return _vectorStamp();
  }

  Widget _vectorStamp() {
    return Transform.rotate(
      angle: -0.14,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: accentColor.withValues(alpha: 0.78),
            width: 2.2,
          ),
          color: accentColor.withValues(alpha: 0.05),
        ),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: accentColor.withValues(alpha: 0.45),
              width: 1,
            ),
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    entityName.trim().isEmpty ? 'مُنظّم' : entityName.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                      color: accentColor.withValues(alpha: 0.9),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      border: Border.symmetric(
                        horizontal: BorderSide(
                          color: accentColor.withValues(alpha: 0.65),
                          width: 0.8,
                        ),
                      ),
                    ),
                    child: Text(
                      'ختم معتمد',
                      style: TextStyle(
                        fontSize: 7.5,
                        fontWeight: FontWeight.bold,
                        color: accentColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
