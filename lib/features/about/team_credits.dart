import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';
import '../auth/data/dev_auth_provider.dart';

enum CreditSection {
  development('Development team'),
  contributors('Contributors');

  const CreditSection(this.title);
  final String title;
}

class TeamCredit {
  const TeamCredit({
    this.id,
    required this.name,
    required this.section,
    this.contribution = '',
    this.github = '',
    this.linkedin = '',
    this.order = 0,
  });

  final String? id;
  final CreditSection section;
  final String name, contribution, github, linkedin;
  final int order;

  factory TeamCredit.fromJson(Map<String, dynamic> row) => TeamCredit(
        id: row['id'] as String,
        name: row['display_name'] as String,
        section: CreditSection.values.byName(row['section'] as String),
        contribution: row['contribution'] as String,
        github: row['github'] as String,
        linkedin: row['linkedin'] as String,
        order: row['sort_order'] as int,
      );

  Map<String, dynamic> toJson() => {
        if (id != null) 'id': id,
        'display_name': name,
        'section': section.name,
        'contribution': contribution,
        'github': github,
        'linkedin': linkedin,
        'sort_order': order,
      };
}

final teamRepositoryProvider = Provider<TeamRepository>((ref) {
  if (ref.watch(devModeProvider)) return PreviewTeamRepository();
  return _SupabaseTeam(ref.watch(supabaseClientProvider));
});

final teamCreditsProvider = FutureProvider.autoDispose<List<TeamCredit>>(
    (ref) => ref.watch(teamRepositoryProvider).load());

final savedCreditsProvider = FutureProvider.autoDispose<List<TeamCredit>?>(
    (ref) => ref.watch(teamRepositoryProvider).saved());

abstract class TeamRepository {
  Future<List<TeamCredit>> load();
  Future<List<TeamCredit>?> saved() async => null;
  Future<void> save(TeamCredit credit);
  Future<void> remove(String id);
}

class _SupabaseTeam extends TeamRepository {
  _SupabaseTeam(this.client);
  final SupabaseClient client;
  static const _cache = 'publicTeamCredits.v1';
  SupabaseQueryBuilder get _table => client.from('app_team_credits');

  @override
  Future<List<TeamCredit>> load() async {
    final rows = await _table
        .select()
        .order('sort_order')
        .order('display_name')
        .order('id')
        .timeout(const Duration(seconds: 10));
    final result = rows.map(TeamCredit.fromJson).toList();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cache, jsonEncode(result));
    } catch (_) {
      // A device cache failure must not hide a successful response.
    }
    return result;
  }

  @override
  Future<List<TeamCredit>?> saved() async {
    final raw = (await SharedPreferences.getInstance()).getString(_cache);
    if (raw == null) return null;
    return (jsonDecode(raw) as List)
        .cast<Map<String, dynamic>>()
        .map(TeamCredit.fromJson)
        .toList();
  }

  @override
  Future<void> save(TeamCredit credit) async {
    final values = credit.toJson()..remove('id');
    final request = credit.id == null
        ? _table.insert(values)
        : _table.update(values).eq('id', credit.id!);
    await request.select('id').single().timeout(const Duration(seconds: 20));
  }

  @override
  Future<void> remove(String id) async {
    await _table
        .delete()
        .eq('id', id)
        .select('id')
        .single()
        .timeout(const Duration(seconds: 20));
  }
}

class PreviewTeamRepository extends TeamRepository {
  int _next = 0;
  final _items = <TeamCredit>[];

  @override
  Future<List<TeamCredit>> load() async => [..._items]..sort((a, b) {
      final order = a.order.compareTo(b.order);
      return order != 0 ? order : a.name.compareTo(b.name);
    });

  @override
  Future<void> save(TeamCredit credit) async {
    if (credit.id != null) await remove(credit.id!);
    _items.add(
        TeamCredit.fromJson({'id': 'preview-${_next++}', ...credit.toJson()}));
  }

  @override
  Future<void> remove(String id) async => _items.removeWhere((e) => e.id == id);
}
