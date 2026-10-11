import 'package:flutter/material.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';

class MainPagePlaceholder extends StatelessWidget {
  const MainPagePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: EmptyView(
        title: 'Official Campus Feed',
        subtitle:
            'Phase 2 feature: Club announcements, official notices, and the Student Council approval workflow will appear here.',
        icon: Icons.campaign_outlined,
      ),
    );
  }
}
