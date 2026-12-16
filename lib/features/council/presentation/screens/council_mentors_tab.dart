import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/mentor/data/mentor_providers.dart';
import 'package:college_buddy/features/mentor/data/mentor_repository.dart';
import 'package:college_buddy/features/mentor/domain/mentor_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../widgets/user_search_delegate.dart';

class CouncilMentorsTab extends ConsumerWidget {
  const CouncilMentorsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mentorsAsync = ref.watch(studentMentorsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);

    return mentorsAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
        message: AppErrorHandler.message(
          e,
          'We couldn’t load Student Mentors.',
        ),
        onRetry: () => ref.invalidate(studentMentorsProvider),
      ),
      data: (mentors) {
        return RefreshIndicator(
          color: colorScheme.primary,
          onRefresh: () async => ref.invalidate(studentMentorsProvider),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CampusHeader(
                        icon: Icons.supervisor_account_outlined,
                        title: 'Student Mentors',
                        subtitle:
                            'Select students to serve as Student Mentors. Appointed mentors can select their mentees and publish mentor updates.',
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Mentors  ',
                                    style: AppTextStyles.titleMedium.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.adaptiveTextPrimary(
                                        brightness,
                                      ),
                                    ),
                                  ),
                                  TextSpan(
                                    text: '${mentors.length}',
                                    style: AppTextStyles.titleMedium.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: () =>
                                _addMentor(context, ref, mentors),
                            icon: const Icon(
                              Icons.person_add_outlined,
                              size: 16,
                            ),
                            label: const Text('Add Mentor'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
              if (mentors.isEmpty)
                const SliverFillRemaining(
                  child: EmptyView(
                    icon: Icons.supervisor_account_outlined,
                    title: 'No Student Mentors Yet',
                    subtitle:
                        'Tap "Add Mentor" to select students who will act as Student Mentors.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  sliver: SliverList.separated(
                    itemCount: mentors.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) => _MentorCard(
                      mentor: mentors[i],
                      borderColor: borderColor,
                      brightness: brightness,
                      onRemove: () =>
                          _removeMentor(context, ref, mentors[i]),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _addMentor(
    BuildContext context,
    WidgetRef ref,
    List<StudentMentorAssignment> existing,
  ) async {
    final profile = await showSearch(
      context: context,
      delegate: UserSearchDelegate(ref),
    );
    if (profile == null || !context.mounted) return;

    final alreadyAssigned = existing.any((m) => m.userId == profile.id);
    if (alreadyAssigned) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${profile.fullName ?? 'This student'} is already a Student Mentor.',
          ),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          title: Text(
            'Appoint Student Mentor?',
            style: TextStyle(
              color: AppColors.adaptiveTextPrimary(brightness),
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            '${profile.fullName ?? 'This student'} (${profile.rollNo ?? '—'}) will get access to the Student Mentor dashboard to manage mentees and post updates.',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.adaptiveTextSecondary(brightness),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: AppColors.adaptiveTextSecondary(brightness),
                ),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('Appoint'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (ref.read(devModeProvider)) {
        final current = ref.read(devStudentMentorsProvider).toList();
        current.add(
          StudentMentorAssignment(
            rowId: 'dev-sm-${DateTime.now().microsecondsSinceEpoch}',
            userId: profile.id,
            fullName: profile.fullName ?? 'Unnamed',
            rollNo: profile.rollNo ?? '—',
            email: profile.email,
            year: profile.year,
            departmentCode: profile.department?.code,
          ),
        );
        ref.read(devStudentMentorsProvider.notifier).state = current;
      } else {
        await ref
            .read(mentorRepositoryProvider)
            .assignStudentMentor(profile.id);
      }
      ref.invalidate(studentMentorsProvider);
      if (context.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '${profile.fullName ?? 'Student'} appointed as Student Mentor.',
            ),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              AppErrorHandler.message(
                e,
                'We couldn’t appoint this Student Mentor. Please try again.',
              ),
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _removeMentor(
    BuildContext context,
    WidgetRef ref,
    StudentMentorAssignment mentor,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          title: Text(
            'Remove Student Mentor?',
            style: TextStyle(
              color: AppColors.adaptiveTextPrimary(brightness),
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            '${mentor.fullName} (${mentor.rollNo}) will lose Student Mentor access immediately.',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.adaptiveTextSecondary(brightness),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: AppColors.adaptiveTextSecondary(brightness),
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (ref.read(devModeProvider)) {
        ref.read(devStudentMentorsProvider.notifier).state = ref
            .read(devStudentMentorsProvider)
            .where((m) => m.rowId != mentor.rowId)
            .toList();
      } else {
        await ref
            .read(mentorRepositoryProvider)
            .removeStudentMentor(mentor.rowId);
      }
      ref.invalidate(studentMentorsProvider);
      if (context.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('${mentor.fullName} removed from Student Mentors.'),
            backgroundColor: AppColors.warning,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              AppErrorHandler.message(
                e,
                'We couldn’t remove this Student Mentor. Refresh and try again.',
              ),
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }
}

class _MentorCard extends StatelessWidget {
  const _MentorCard({
    required this.mentor,
    required this.borderColor,
    required this.brightness,
    required this.onRemove,
  });

  final StudentMentorAssignment mentor;
  final Color borderColor;
  final Brightness brightness;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final initial =
        mentor.fullName.isNotEmpty ? mentor.fullName[0].toUpperCase() : 'M';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: colorScheme.primary.withValues(alpha: 0.12),
            child: Text(
              initial,
              style: TextStyle(
                color: colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        mentor.fullName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: colorScheme.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        'MENTOR',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    mentor.rollNo,
                    if (mentor.departmentCode != null) mentor.departmentCode!,
                    if (mentor.year != null) 'Year ${mentor.year}',
                  ].join(' · '),
                  style: TextStyle(fontSize: 12, color: textSecondary),
                ),
                if (mentor.email.isNotEmpty)
                  Text(
                    mentor.email,
                    style: TextStyle(fontSize: 11, color: textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(
              Icons.person_remove_outlined,
              size: 18,
              color: AppColors.danger,
            ),
            tooltip: 'Remove mentor',
            visualDensity: VisualDensity.compact,
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
