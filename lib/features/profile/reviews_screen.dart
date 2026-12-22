import 'package:flutter/material.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/repos.dart';
import 'public_profile.dart';

class ReviewsScreen extends StatefulWidget {
  final String userId;
  const ReviewsScreen({super.key, required this.userId});
  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  List<Review>? _items;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await ReviewRepo().forUser(widget.userId);
      if (mounted) setState(() {
        _items = r;
        _err = null;
      });
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Reviews'),
          Expanded(
            child: _err != null
                ? ErrorState(_err!, onRetry: _load)
                : items == null
                    ? Center(child: CircularProgressIndicator(color: V.maroon))
                    : items.isEmpty
                        ? const EmptyState('No reviews yet.', icon: VI.star)
                        : RefreshIndicator(
                            color: V.maroon,
                            onRefresh: _load,
                            child: ListView.builder(
                              padding: const EdgeInsets.only(top: 8, bottom: 40),
                              itemCount: items.length,
                              itemBuilder: (c, i) => ReviewTile(items[i]),
                            ),
                          ),
          ),
        ]),
      ),
    );
  }
}
