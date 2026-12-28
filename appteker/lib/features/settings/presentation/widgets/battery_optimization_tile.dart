import 'package:flutter/material.dart';

import 'package:aheeapp/core/services/battery_optimization_bridge.dart';
import 'package:aheeapp/core/theme/app_colors.dart';

class BatteryOptimizationTile extends StatefulWidget {
  final Color accentColor;

  const BatteryOptimizationTile({
    super.key,
    this.accentColor = AppColors.primary,
  });

  @override
  State<BatteryOptimizationTile> createState() =>
      _BatteryOptimizationTileState();
}

class _BatteryOptimizationTileState extends State<BatteryOptimizationTile>
    with WidgetsBindingObserver {
  bool? _isIgnoring;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkStatus();
    }
  }

  Future<void> _checkStatus() async {
    final status =
        await BatteryOptimizationBridge.isIgnoringBatteryOptimizations();
    if (mounted) {
      setState(() => _isIgnoring = status);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!BatteryOptimizationBridge.isSupported) {
      return const SizedBox.shrink();
    }

    final optimizedRestricted = _isIgnoring == false;
    final statusColor =
        optimizedRestricted ? AppColors.statusWarning : AppColors.statusActive;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: statusColor.withValues(alpha: 0.08),
        border: Border.all(color: statusColor.withValues(alpha: 0.3)),
      ),
      child: ListTile(
        leading: Icon(
          optimizedRestricted
              ? Icons.battery_alert_rounded
              : Icons.battery_charging_full_rounded,
          color: statusColor,
        ),
        title: Text(
          optimizedRestricted
              ? 'النظام يقيّد التنبيهات في الخلفية'
              : _isIgnoring == true
                  ? 'التنبيهات بالخلفية تعمل بدون قيود'
                  : 'فحص قيود البطارية للتنبيهات',
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          optimizedRestricted
              ? 'اضغط للسماح للتطبيق بالعمل بدون قيود بطارية لضمان وصول المنبّه'
              : 'مهم لأجهزة شاومي وسامسونج وهواوي لوصول المنبهات بدقة',
          style: const TextStyle(fontSize: 11.5),
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          size: 15,
          color: widget.accentColor,
        ),
        onTap: () async {
          await BatteryOptimizationBridge.openBatteryOptimizationSettings();
        },
      ),
    );
  }
}
