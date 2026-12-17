import 'package:material_ui/material_ui.dart';

import '../widgets/study_reminders_section.dart';

class SetRemindersScreen extends StatelessWidget {
  const SetRemindersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Set reminders')),
      body: const StudyRemindersSection(showHeading: false),
    );
  }
}
