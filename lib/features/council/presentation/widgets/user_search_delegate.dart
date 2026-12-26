import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import '../../../profile/domain/profile_model.dart';
import '../../data/council_repository.dart';

/// A SearchDelegate that searches profiles by name or roll number.
/// Each result shows the user's existing role assignments so the assigner
/// can see at a glance if someone already holds multiple positions.
///
/// Usage:
/// ```dart
/// final profile = await showSearch<ProfileModel?>(
///   context: context,
///   delegate: UserSearchDelegate(ref),
/// );
/// ```
class UserSearchDelegate extends SearchDelegate<ProfileModel?> {
  UserSearchDelegate(this._ref)
      : super(searchFieldLabel: 'Search by name or roll number');

  final WidgetRef _ref;
  List<ProfileModel> _results = [];

  @override
  ThemeData appBarTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.colorScheme.onSurface),
        titleTextStyle: AppTextStyles.titleMedium
            .copyWith(color: theme.colorScheme.onSurface),
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: TextStyle(
          color: AppColors.adaptiveTextSecondary(theme.brightness),
        ),
        border: InputBorder.none,
      ),
    );
  }

  @override
  List<Widget> buildActions(BuildContext context) => [
        if (query.isNotEmpty)
          IconButton(
            tooltip: 'Clear search',
            icon: const Icon(Icons.clear, size: 20),
            onPressed: () => query = '',
          ),
      ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
        tooltip: 'Close search',
        icon: const Icon(Icons.arrow_back, size: 20),
        onPressed: () => close(context, null),
      );

  @override
  Widget buildResults(BuildContext context) => _buildList(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildList(context);

  Widget _buildList(BuildContext context) {
    if (query.trim().isEmpty) {
      return Center(
        child: Text(
          'Type a name or roll number to search',
          style: TextStyle(
            color:
                AppColors.adaptiveTextSecondary(Theme.of(context).brightness),
          ),
        ),
      );
    }

    return FutureBuilder<List<ProfileModel>>(
      future: _ref.read(councilRepositoryProvider).searchUsers(query),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingView();
        }
        if (snapshot.hasError) {
          return Center(
              child: Text(AppErrorHandler.message(snapshot.error,
                  'We couldn’t search for students. Try again.')));
        }
        _results = snapshot.data ?? [];
        if (_results.isEmpty) {
          return Center(
            child: Text(
              'No students found for "$query"',
              style: TextStyle(
                color: AppColors.adaptiveTextSecondary(
                    Theme.of(context).brightness),
              ),
            ),
          );
        }
        return ListView.separated(
          itemCount: _results.length,
          separatorBuilder: (_, __) => Divider(
            height: 1,
            color: AppColors.adaptiveBorder(Theme.of(context).brightness),
          ),
          itemBuilder: (context, i) {
            final p = _results[i];
            return _SearchResultTile(
              profile: p,
              onSelect: () => close(context, p),
            );
          },
        );
      },
    );
  }
}

// ── Individual result tile with existing-posts badge ─────────────────────────

class _SearchResultTile extends StatefulWidget {
  const _SearchResultTile({
    required this.profile,
    required this.onSelect,
  });

  final ProfileModel profile;
  final VoidCallback onSelect;

  @override
  State<_SearchResultTile> createState() => _SearchResultTileState();
}

class _SearchResultTileState extends State<_SearchResultTile> {
  // We use a local FutureBuilder here so each tile fetches its own posts
  // lazily — no need to pass WidgetRef down.
  late final Future<List<String>> _postsFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Read the repo once — ProviderScope is accessible via context here
    // because UserSearchDelegate is opened inside the app widget tree.
    final container = ProviderScope.containerOf(context);
    _postsFuture = container
        .read(councilRepositoryProvider)
        .getUserExistingPosts(widget.profile.id);
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.profile.fullName ?? 'Unnamed';
    final roll = widget.profile.rollNo ?? '—';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'S';
    final theme = Theme.of(context);
    final brightness = theme.brightness;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: theme.colorScheme.primary,
        child: Text(
          initial,
          style: TextStyle(
            color: theme.colorScheme.onPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      title: Text(
        name,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: AppColors.adaptiveTextPrimary(brightness),
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$roll · ${widget.profile.email}',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.adaptiveTextSecondary(brightness),
            ),
          ),
          // Existing posts row
          FutureBuilder<List<String>>(
            future: _postsFuture,
            builder: (ctx, snap) {
              final posts = snap.data ?? [];
              if (posts.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: posts.map((p) => _PostBadge(label: p)).toList(),
                ),
              );
            },
          ),
        ],
      ),
      isThreeLine: true,
      onTap: widget.onSelect,
    );
  }
}

class _PostBadge extends StatelessWidget {
  const _PostBadge({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: colorScheme.primary,
        ),
      ),
    );
  }
}
