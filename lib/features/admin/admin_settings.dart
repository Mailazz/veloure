import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/v4.dart';

/// Saari prices, payment number aur flags yahin se badalti hain (app_settings table).
class AdminSettingsScreen extends ConsumerStatefulWidget {
  const AdminSettingsScreen({super.key});
  @override
  ConsumerState<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends ConsumerState<AdminSettingsScreen> {
  Map<String, dynamic>? _raw;
  String? _err;
  String? _saving;

  final _ep = TextEditingController();
  final _jc = TextEditingController();
  final _title = TextEditingController();
  final _days = List.generate(3, (_) => TextEditingController());
  final _prices = List.generate(3, (_) => TextEditingController());
  final _vfee = TextEditingController();
  final _pro = TextEditingController();
  final _com = TextEditingController();
  final _nuMax = TextEditingController();
  final _nuDays = TextEditingController();
  final _normal = TextEditingController();
  final _thr = TextEditingController();
  bool _vOn = false, _proOn = false, _comOn = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_ep, _jc, _title, ..._days, ..._prices, _vfee, _pro, _com, _nuMax, _nuDays, _normal, _thr]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _o(String k) => _raw![k] is Map ? Map<String, dynamic>.from(_raw![k] as Map) : <String, dynamic>{};

  Future<void> _load() async {
    setState(() => _err = null);
    try {
      final rows = await db.from('app_settings').select();
      _raw = {for (final r in (rows as List)) (r as Map)['key'].toString(): r['value']};
      final pm = _o('payment_methods');
      _ep.text = (pm['easypaisa'] ?? '').toString();
      _jc.text = (pm['jazzcash'] ?? '').toString();
      _title.text = (pm['account_title'] ?? '').toString();
      final plans = (_raw!['boost_plans'] as List?) ?? [];
      for (var i = 0; i < 3; i++) {
        final p = i < plans.length ? plans[i] as Map : null;
        _days[i].text = p == null ? '' : '${p['days']}';
        _prices[i].text = p == null ? '' : '${p['price']}';
      }
      final vf = _o('verification_fee');
      _vOn = vf['enabled'] == true;
      _vfee.text = '${vf['price'] ?? 0}';
      final pro = _o('pro_plan');
      _proOn = pro['enabled'] == true;
      _pro.text = '${pro['price_monthly'] ?? 0}';
      final com = _o('commission');
      _comOn = com['enabled'] == true;
      _com.text = '${com['percent'] ?? 0}';
      final nu = _o('new_user_limits');
      _nuMax.text = '${nu['max_active_listings'] ?? 3}';
      _nuDays.text = '${nu['days'] ?? 14}';
      _normal.text = '${_raw!['normal_listing_limit'] ?? 15}';
      _thr.text = '${_raw!['report_autohide_threshold'] ?? 3}';
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  int _i(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;

  Future<void> _save(String label, List<(String, dynamic)> kv) async {
    setState(() => _saving = label);
    try {
      for (final e in kv) {
        await AdminRepo().setSetting(e.$1, e.$2);
      }
      ref.invalidate(settingsP);
      if (mounted) toast(context, '$label saved');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  Widget _sw(String t, bool v, ValueChanged<bool> f) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(t, style: ts(13, w: FontWeight.w500)),
        value: v,
        activeColor: V.brand,
        onChanged: f,
      );

  Widget _num(TextEditingController c, String hint) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: VField(controller: c, hint: hint, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]),
      );

  Widget _save_(String label, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: PillButton('SAVE ${label.toUpperCase()}', height: 46, loading: _saving == label, onPressed: _saving != null ? null : f),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Settings & prices'),
          Expanded(
            child: _err != null
                ? ErrorState(_err!, onRetry: _load)
                : _raw == null
                    ? Center(child: CircularProgressIndicator(color: V.maroon))
                    : ListView(padding: const EdgeInsets.fromLTRB(24, 0, 24, 50), children: [
                        const Heading('Payment numbers', padding: EdgeInsets.fromLTRB(0, 10, 0, 10)),
                        VField(controller: _ep, hint: 'Easypaisa number', keyboard: TextInputType.phone),
                        const SizedBox(height: 10),
                        VField(controller: _jc, hint: 'JazzCash number', keyboard: TextInputType.phone),
                        const SizedBox(height: 10),
                        VField(controller: _title, hint: 'Account title (name on account)'),
                        _save_('Payment numbers', () => _save('Payment numbers', [
                              ('payment_methods', {'easypaisa': _ep.text.trim(), 'jazzcash': _jc.text.trim(), 'account_title': _title.text.trim()})
                            ])),
                        const Heading('Boost plans (Rs)', padding: EdgeInsets.fromLTRB(0, 18, 0, 10)),
                        for (var i = 0; i < 3; i++)
                          Row(children: [
                            Expanded(child: _num(_days[i], 'Days')),
                            const SizedBox(width: 10),
                            Expanded(child: _num(_prices[i], 'Price')),
                          ]),
                        _save_('Boost plans', () {
                          final plans = <Map<String, dynamic>>[];
                          for (var i = 0; i < 3; i++) {
                            if (_i(_days[i]) > 0 && _i(_prices[i]) > 0) plans.add({'id': 'b${_i(_days[i])}', 'days': _i(_days[i]), 'price': _i(_prices[i])});
                          }
                          if (plans.isEmpty) {
                            toast(context, 'Add at least one plan.', error: true);
                            return;
                          }
                          _save('Boost plans', [('boost_plans', plans)]);
                        }),
                        const Heading('Verified badge fee', padding: EdgeInsets.fromLTRB(0, 18, 0, 4)),
                        _sw('Charge a fee', _vOn, (v) => setState(() => _vOn = v)),
                        _num(_vfee, 'Fee (Rs)'),
                        _save_('Verification fee', () => _save('Verification fee', [('verification_fee', {'enabled': _vOn, 'price': _i(_vfee)})])),
                        const Heading('Veloure Pro', padding: EdgeInsets.fromLTRB(0, 18, 0, 4)),
                        _sw('Pro plan on', _proOn, (v) => setState(() => _proOn = v)),
                        _num(_pro, 'Price per month (Rs)'),
                        _save_('Pro plan', () => _save('Pro plan', [('pro_plan', {'enabled': _proOn, 'price_monthly': _i(_pro)})])),
                        const Heading('Commission (keep off)', padding: EdgeInsets.fromLTRB(0, 18, 0, 4)),
                        _sw('Commission on', _comOn, (v) => setState(() => _comOn = v)),
                        _num(_com, 'Percent'),
                        _save_('Commission', () => _save('Commission', [('commission', {'enabled': _comOn, 'percent': _i(_com)})])),
                        const Heading('Limits & safety', padding: EdgeInsets.fromLTRB(0, 18, 0, 10)),
                        _num(_nuMax, 'New member: max active listings'),
                        _num(_nuDays, 'Days a member counts as new'),
                        _num(_normal, 'Everyone else: max active listings'),
                        _num(_thr, 'Reports that auto-hide a listing'),
                        _save_('Limits', () => _save('Limits', [
                              ('new_user_limits', {'max_active_listings': _i(_nuMax), 'days': _i(_nuDays)}),
                              ('normal_listing_limit', _i(_normal)),
                              ('report_autohide_threshold', _i(_thr)),
                            ])),
                      ]),
          ),
        ]),
      ),
    );
  }
}
