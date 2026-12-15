import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/design_tokens.dart';
import '../../../../core/errors/app_error_handler.dart';
import '../../../../core/widgets/campus_design.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../about/about_screen.dart';
import '../../data/feedback_repository.dart';

/// Student screen to rate College Buddy (1-5 stars) and optionally add a note.
class ReviewAppScreen extends ConsumerStatefulWidget {
  const ReviewAppScreen({super.key});

  /// Pushes [ReviewAppScreen] from Settings.
  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ReviewAppScreen()),
      );

  @override
  ConsumerState<ReviewAppScreen> createState() => _ReviewAppScreenState();
}

class _ReviewAppScreenState extends ConsumerState<ReviewAppScreen> {
  static const _ratingLabels = [
    'Poor',
    'Fair',
    'Good',
    'Very good',
    'Excellent',
  ];

  final _messageCtrl = TextEditingController();
  int _rating = 0;
  bool _showRatingError = false;
  bool _submitting = false;
  String? _submitError;

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_rating < 1 || _rating > 5) {
      setState(() => _showRatingError = true);
      return;
    }

    setState(() {
      _submitting = true;
      _showRatingError = false;
      _submitError = null;
    });

    final version = ref.read(installedVersionProvider).valueOrNull ?? '';
    try {
      await ref.read(feedbackRepositoryProvider).submitReview(
            rating: _rating,
            message: _messageCtrl.text,
            appVersion: version,
            platform: currentFeedbackPlatform(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thank you for reviewing College Buddy!')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitError = AppErrorHandler.message(
          e,
          'Could not submit your review. Please try again.',
          submission: true,
        );
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final starColor = theme.brightness == Brightness.dark
        ? AppColors.gold
        : AppColors.bronze;

    return _FeedbackFormPage(
      title: 'Review App',
      headerIcon: Icons.star_rounded,
      headerTitle: 'How has College Buddy been?',
      headerSubtitle:
          'Tap a star rating below. Adding a message is completely optional.',
      submitLabel: 'Submit Review',
      submitting: _submitting,
      submitError: _submitError,
      onSubmit: _submit,
      bodyChildren: [
        Card(
          child: Padding(
            padding: AppSpacing.paddingMd,
            child: Column(
              children: [
                Text(
                  _rating == 0
                      ? 'Tap a star to rate'
                      : '$_rating / 5 · ${_ratingLabels[_rating - 1]}',
                  style: AppTextStyles.titleSmall.copyWith(
                    color: _rating == 0
                        ? AppColors.adaptiveTextSecondary(theme.brightness)
                        : starColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                AppSpacing.gapH12,
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (index) {
                    final star = index + 1;
                    final selected = star <= _rating;
                    return IconButton(
                      key: Key('review-star-$star'),
                      tooltip: '$star star${star == 1 ? '' : 's'}',
                      iconSize: 36,
                      onPressed: _submitting
                          ? null
                          : () => setState(() {
                                _rating = star;
                                _showRatingError = false;
                              }),
                      icon: Icon(
                        selected
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: selected
                            ? starColor
                            : AppColors.adaptiveTextMuted(theme.brightness),
                      ),
                    );
                  }),
                ),
                if (_showRatingError) ...[
                  AppSpacing.gapH8,
                  Text(
                    'Please select a star rating.',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: theme.colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        AppSpacing.gapH16,
        TextFormField(
          controller: _messageCtrl,
          enabled: !_submitting,
          maxLines: 5,
          maxLength: maxFeedbackMessageLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Message (optional)',
            hintText: 'Share suggestions or what you enjoy about the app...',
            alignLabelWithHint: true,
          ),
        ),
      ],
    );
  }
}

/// Student screen to report an app problem with a compulsory description.
class ReportProblemScreen extends ConsumerStatefulWidget {
  const ReportProblemScreen({super.key});

  /// Pushes [ReportProblemScreen] from Settings.
  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ReportProblemScreen()),
      );

  @override
  ConsumerState<ReportProblemScreen> createState() =>
      _ReportProblemScreenState();
}

class _ReportProblemScreenState extends ConsumerState<ReportProblemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _messageCtrl = TextEditingController();
  bool _submitting = false;
  String? _submitError;

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _submitError = null;
    });

    final version = ref.read(installedVersionProvider).valueOrNull ?? '';
    try {
      await ref.read(feedbackRepositoryProvider).submitProblemReport(
            message: _messageCtrl.text,
            appVersion: version,
            platform: currentFeedbackPlatform(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Problem report sent. Thank you for letting us know!'),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitError = AppErrorHandler.message(
          e,
          'Could not send your report. Please try again.',
          submission: true,
        );
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final version = ref.watch(installedVersionProvider).valueOrNull;
    final brightness = Theme.of(context).brightness;

    return Form(
      key: _formKey,
      child: _FeedbackFormPage(
        title: 'Report a Problem',
        headerIcon: Icons.report_problem_outlined,
        headerTitle: 'Report a problem',
        headerSubtitle:
            'Tell us what went wrong and where it happened so the team can fix it.',
        submitLabel: 'Send Report',
        submitting: _submitting,
        submitError: _submitError,
        onSubmit: _submit,
        bodyChildren: [
          TextFormField(
            controller: _messageCtrl,
            enabled: !_submitting,
            maxLines: 6,
            maxLength: maxFeedbackMessageLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Problem details *',
              hintText:
                  'Describe what happened, which screen you were on, or steps to reproduce...',
              alignLabelWithHint: true,
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please describe the problem.';
              }
              return null;
            },
          ),
          AppSpacing.gapH8,
          Text(
            version == null || version.isEmpty
                ? 'Device platform is attached automatically to help diagnose issues.'
                : 'App version $version and device platform are attached automatically.',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.adaptiveTextSecondary(brightness),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedbackFormPage extends StatelessWidget {
  const _FeedbackFormPage({
    required this.title,
    required this.headerIcon,
    required this.headerTitle,
    required this.headerSubtitle,
    required this.submitLabel,
    required this.submitting,
    required this.submitError,
    required this.onSubmit,
    required this.bodyChildren,
  });

  final String title;
  final IconData headerIcon;
  final String headerTitle;
  final String headerSubtitle;
  final String submitLabel;
  final bool submitting;
  final String? submitError;
  final VoidCallback onSubmit;
  final List<Widget> bodyChildren;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: AppSpacing.screenPadding,
          children: [
            CampusHeader(
              icon: headerIcon,
              title: headerTitle,
              subtitle: headerSubtitle,
            ),
            AppSpacing.gapH20,
            ...bodyChildren,
            if (submitError != null) ...[
              AppSpacing.gapH12,
              InlineFailure(message: submitError!, onRetry: onSubmit),
            ],
            AppSpacing.gapH24,
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: submitting ? null : onSubmit,
                child: submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(submitLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
