import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/presentation/widgets/campus_post_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DrCouncilMessagesTab extends ConsumerWidget {
  const DrCouncilMessagesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messagesAsync = ref.watch(drCouncilMessagesProvider);

    return messagesAsync.when(
      loading: () => const LoadingView(message: 'Loading Council messages...'),
      error: (error, stackTrace) => ErrorView(
        message: AppErrorHandler.message(
            error, 'We couldn’t load Council messages.'),
        onRetry: () => ref.invalidate(drCouncilMessagesProvider),
      ),
      data: (messages) => RefreshIndicator(
        onRefresh: () async => ref.invalidate(drCouncilMessagesProvider),
        child: messages.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 72),
                  EmptyView(
                    icon: Icons.campaign_outlined,
                    title: 'No Council messages yet',
                    subtitle:
                        'Messages sent to you by Student Council will appear here.',
                  ),
                ],
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(top: 8, bottom: 24),
                children: [
                  for (final message in messages)
                    CampusPostCard(
                      post: message,
                      highlightLabel: 'COUNCIL MESSAGE',
                    ),
                ],
              ),
      ),
    );
  }
}
