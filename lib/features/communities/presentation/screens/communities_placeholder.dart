import 'package:material_ui/material_ui.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';

class CommunitiesPlaceholder extends StatelessWidget {
  const CommunitiesPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: EmptyView(
        title: 'Campus Communities',
        subtitle:
            'Phase 3 feature: Club directory, class announcements (gated by CR/ACR), department news, and sports notices will be housed here.',
        icon: Icons.groups_outlined,
      ),
    );
  }
}
