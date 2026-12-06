import 'package:flutter/material.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repos.dart';

/// Settings -> Saved alerts: user ke saved searches, delete kar sakta hai.
class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});
  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  final _repo = ListingRepo();
  List<Map<String, dynamic>>? _items;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _repo.mySavedSearches();
      if (mounted) setState(() {
            _items = r;
            _err = null;
          });
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  Future<void> _delete(String id) async {
    try {
      await _repo.deleteSavedSearch(id);
      if (mounted) setState(() => _items = _items!.where((x) => x['id'] != id).toList());
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Saved alerts'),
          Expanded(
            child: _err != null
                ? ErrorState(_err!, onRetry: _load)
                : items == null
                    ? const Center(child: CircularProgressIndicator(color: V.maroon))
                    : items.isEmpty
                        ? const EmptyState(
                            'No alerts yet.\nOpen Search, tap the filter icon, set what you want and choose "Save this search as an alert".',
                            icon: VI.bell)
                        : ListView.separated(
                            padding: const EdgeInsets.only(bottom: 40),
                            itemCount: items.length,
                            separatorBuilder: (_, __) => const Divider(height: 1, color: V.divider, indent: 20, endIndent: 20),
                            itemBuilder: (c, i) {
                              final a = items[i];
                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                                leading: const Icon(VI.bell, color: V.maroon),
                                title: Text((a['label'] ?? 'My alert').toString(), style: ts(13.5, w: FontWeight.w500)),
                                subtitle: Text('We notify you when a new matching listing goes live.',
                                    style: ts(11, w: FontWeight.w300, color: V.muted)),
                                trailing: IconButton(
                                  icon: const Icon(VI.trash, size: 20, color: V.muted),
                                  onPressed: () => _delete(a['id'].toString()),
                                ),
                              );
                            },
                          ),
          ),
        ]),
      ),
    );
  }
}
