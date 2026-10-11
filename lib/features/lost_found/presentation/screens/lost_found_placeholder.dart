import 'package:flutter/material.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';

class LostFoundPlaceholder extends StatelessWidget {
  const LostFoundPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: EmptyView(
        title: 'Lost & Found',
        subtitle:
            'Phase 4 feature: Report lost campus items, browse items found across campus, and verify hand-in locations (e.g. security cabin, department office).',
        icon: Icons.find_in_page_outlined,
      ),
    );
  }
}
