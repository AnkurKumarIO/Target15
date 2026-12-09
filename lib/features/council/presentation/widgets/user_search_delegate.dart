import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import '../../../profile/domain/profile_model.dart';
import '../../data/council_repository.dart';

/// A SearchDelegate that searches profiles by name or roll number and
/// returns the selected [ProfileModel].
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
            icon: const Icon(Icons.clear),
            onPressed: () => query = '',
          ),
      ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
        icon: const Icon(Icons.arrow_back),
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
            color: AppColors.adaptiveTextSecondary(
                Theme.of(context).brightness),
          ),
        ),
      );
    }

    return FutureBuilder<List<ProfileModel>>(
      future: _ref.read(councilRepositoryProvider).searchUsers(query),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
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
            final name = p.fullName ?? 'Unnamed';
            final roll = p.rollNo ?? '—';
            final initial = name.isNotEmpty ? name[0].toUpperCase() : 'S';
            final theme = Theme.of(context);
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
                  color:
                      AppColors.adaptiveTextPrimary(theme.brightness),
                ),
              ),
              subtitle: Text(
                '$roll · ${p.email}',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.adaptiveTextSecondary(theme.brightness),
                ),
              ),
              onTap: () => close(context, p),
            );
          },
        );
      },
    );
  }
}
