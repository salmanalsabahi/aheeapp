import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

class CurrencyOption {
  final String code;
  final String symbol;
  final String nameAr;
  final String nameEn;

  const CurrencyOption({
    required this.code,
    required this.symbol,
    required this.nameAr,
    required this.nameEn,
  });
}

const List<CurrencyOption> supportedCurrencies = [
  CurrencyOption(code: 'YER', symbol: 'ر.ي', nameAr: 'ريال يمني', nameEn: 'Yemeni Rial'),
  CurrencyOption(code: 'SAR', symbol: 'ر.س', nameAr: 'ريال سعودي', nameEn: 'Saudi Riyal'),
  CurrencyOption(code: 'USD', symbol: '\$', nameAr: 'دولار أمريكي', nameEn: 'US Dollar'),
  CurrencyOption(code: 'AED', symbol: 'د.إ', nameAr: 'درهم إماراتي', nameEn: 'UAE Dirham'),
  CurrencyOption(code: 'EGP', symbol: 'ج.م', nameAr: 'جنيه مصري', nameEn: 'Egyptian Pound'),
  CurrencyOption(code: 'EUR', symbol: '€', nameAr: 'يورو', nameEn: 'Euro'),
];

/// Approximate rates relative to 1 USD (editable by the merchant/user).
const Map<String, double> defaultUsdRates = {
  'USD': 1.0,
  'SAR': 3.75,
  'AED': 3.67,
  'EUR': 0.92,
  'EGP': 49.5,
  'YER': 535.0,
};

class CurrencyRateService {
  static const String _ratesPrefsKey = 'munazzam_currency_rates_v1';
  final SharedPreferences _prefs;

  CurrencyRateService(this._prefs);

  Map<String, double> loadRates() {
    final rates = Map<String, double>.from(defaultUsdRates);
    final raw = _prefs.getString(_ratesPrefsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            if (k is String && v is num && v > 0) {
              rates[k] = v.toDouble();
            }
          });
        }
      } catch (_) {}
    }
    return rates;
  }

  Future<void> saveRates(Map<String, double> rates) async {
    await _prefs.setString(_ratesPrefsKey, jsonEncode(rates));
  }

  static double convertAmount({
    required double amount,
    required String fromCode,
    required String toCode,
    required Map<String, double> usdRates,
  }) {
    if (fromCode == toCode) return amount;
    final fromRate = usdRates[fromCode] ?? 1.0;
    final toRate = usdRates[toCode] ?? 1.0;
    if (fromRate <= 0) return amount;
    final inUsd = amount / fromRate;
    return inUsd * toRate;
  }

  static String symbolFor(String code) => supportedCurrencies
      .firstWhere(
        (c) => c.code == code,
        orElse: () => supportedCurrencies.first,
      )
      .symbol;
}

final currencyRateServiceProvider = Provider<CurrencyRateService>((ref) {
  return CurrencyRateService(ref.watch(sharedPreferencesProvider));
});

Future<void> showCurrencyConverterSheet(
  BuildContext context,
  WidgetRef ref, {
  required String currentCurrency,
  Future<void> Function(String targetCode, double factor)? onSwitchStoreCurrency,
}) async {
  final service = ref.read(currencyRateServiceProvider);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _CurrencyConverterSheet(
      service: service,
      currentCurrency: currentCurrency,
      onSwitchStoreCurrency: onSwitchStoreCurrency,
    ),
  );
}

class _CurrencyConverterSheet extends StatefulWidget {
  final CurrencyRateService service;
  final String currentCurrency;
  final Future<void> Function(String targetCode, double factor)?
      onSwitchStoreCurrency;

  const _CurrencyConverterSheet({
    required this.service,
    required this.currentCurrency,
    this.onSwitchStoreCurrency,
  });

  @override
  State<_CurrencyConverterSheet> createState() =>
      _CurrencyConverterSheetState();
}

class _CurrencyConverterSheetState extends State<_CurrencyConverterSheet> {
  late final Map<String, double> _rates;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _customToRateCtrl;
  late String _fromCode;
  late String _toCode;

  @override
  void initState() {
    super.initState();
    _rates = widget.service.loadRates();
    _amountCtrl = TextEditingController(text: '100');
    _fromCode = supportedCurrencies.any((c) => c.code == widget.currentCurrency)
        ? widget.currentCurrency
        : supportedCurrencies.first.code;
    _toCode = _fromCode == 'USD' ? 'SAR' : 'USD';
    _customToRateCtrl =
        TextEditingController(text: (_rates[_toCode] ?? 1.0).toString());
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _customToRateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inputVal = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final converted = CurrencyRateService.convertAmount(
      amount: inputVal,
      fromCode: _fromCode,
      toCode: _toCode,
      usdRates: _rates,
    );
    final factor = CurrencyRateService.convertAmount(
      amount: 1.0,
      fromCode: widget.currentCurrency,
      toCode: _toCode,
      usdRates: _rates,
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        16,
        18,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'محول العملات الذكي والتحويل السلس',
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              'حساب سريع بين العملات أو تحويل عملة التسعير بالكامل مع تعديل سعر الصرف.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'المبلغ',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _fromCode,
                    decoration: const InputDecoration(
                      labelText: 'من',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: supportedCurrencies
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.code,
                            child: Text('${c.code} (${c.symbol})'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _fromCode = v);
                    },
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.swap_horiz_rounded),
                  onPressed: () {
                    setState(() {
                      final tmp = _fromCode;
                      _fromCode = _toCode;
                      _toCode = tmp;
                      _customToRateCtrl.text =
                          (_rates[_toCode] ?? 1.0).toString();
                    });
                  },
                ),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _toCode,
                    decoration: const InputDecoration(
                      labelText: 'إلى',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: supportedCurrencies
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.code,
                            child: Text('${c.code} (${c.symbol})'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() {
                          _toCode = v;
                          _customToRateCtrl.text =
                              (_rates[_toCode] ?? 1.0).toString();
                        });
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _customToRateCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'سعر صرف $_toCode مقابل 1 دولار (USD)',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (val) async {
                final parsed = double.tryParse(val.trim());
                if (parsed != null && parsed > 0) {
                  _rates[_toCode] = parsed;
                  await widget.service.saveRates(_rates);
                  if (mounted) setState(() {});
                }
              },
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Text(
                    '${converted.toStringAsFixed(2)} ${CurrencyRateService.symbolFor(_toCode)}',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '1 $_fromCode ≈ ${CurrencyRateService.convertAmount(amount: 1, fromCode: _fromCode, toCode: _toCode, usdRates: _rates).toStringAsFixed(4)} $_toCode',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.onSwitchStoreCurrency != null &&
                _toCode != widget.currentCurrency) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () async {
                  await widget.onSwitchStoreCurrency!(_toCode, factor);
                  if (!context.mounted) return;
                  FocusScope.of(context).unfocus();
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.currency_exchange_rounded, size: 18),
                label: Text(
                  'تحويل عملة المتجر وأسعار الأصناف إلى $_toCode (× ${factor.toStringAsFixed(3)})',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
