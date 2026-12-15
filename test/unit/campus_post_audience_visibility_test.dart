import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/profile/data/profile_repository.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeProfileRepository extends Fake implements ProfileRepository {}

class _TestCurrentProfileNotifier extends CurrentProfileNotifier {
  _TestCurrentProfileNotifier(ProfileModel profile)
      : super(_FakeProfileRepository(), null) {
    state = AsyncValue.data(profile);
  }
}

void main() {
  CampusPostModel post(CampusPostAudience audience) => CampusPostModel(
        id: 'post-${audience.apiValue}',
        authorId: 'council-member',
        kind: PostKind.notice,
        title: 'Audience notice',
        body: 'For the selected audience.',
        audience: audience,
        status: PostStatus.approved,
        createdAt: DateTime(2026, 12, 15),
      );

  test('campus feed only includes posts for the current student year',
      () async {
    final posts = [
      post(CampusPostAudience.everyone),
      post(CampusPostAudience.firstYear).copyWith(id: 'year-1'),
      post(CampusPostAudience.secondYear).copyWith(id: 'year-2'),
      post(CampusPostAudience.thirdYear).copyWith(id: 'year-3'),
      post(CampusPostAudience.departmentCouncil).copyWith(id: 'all-dr'),
      post(CampusPostAudience.specificDr).copyWith(id: 'selected-dr'),
    ];
    final container = ProviderContainer(
      overrides: [
        currentProfileProvider.overrideWith(
          (ref) => _TestCurrentProfileNotifier(devProfile),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(devModeProvider.notifier).loginAsDev();
    container.read(devRoleProvider.notifier).setRole(DevPreviewRole.student);
    container.read(devCampusPostOverridesProvider.notifier).state = posts;

    final feed = await container.read(campusFeedProvider.future);
    final ids = feed.map((post) => post.id).toSet();

    expect(ids, contains('year-3'));
    expect(ids, isNot(contains('year-1')));
    expect(ids, isNot(contains('year-2')));
    expect(ids, isNot(contains('all-dr')));
    expect(ids, isNot(contains('selected-dr')));
  });

  test('year-targeted posts only appear for matching student year', () {
    expect(
      isCampusPostVisibleInStudentFeed(post(CampusPostAudience.firstYear), 1),
      isTrue,
    );
    expect(
      isCampusPostVisibleInStudentFeed(post(CampusPostAudience.firstYear), 2),
      isFalse,
    );
    expect(
      isCampusPostVisibleInStudentFeed(post(CampusPostAudience.secondYear), 1),
      isFalse,
    );
    expect(
      isCampusPostVisibleInStudentFeed(post(CampusPostAudience.thirdYear), 3),
      isTrue,
    );
    expect(
      isCampusPostVisibleInStudentFeed(
          post(CampusPostAudience.secondYear), null),
      isFalse,
    );
  });

  test('DR and ADR messages are excluded from the student feed', () {
    expect(
      isCampusPostVisibleInStudentFeed(
        post(CampusPostAudience.departmentCouncil),
        2,
      ),
      isFalse,
    );
    expect(
      isCampusPostVisibleInStudentFeed(
        post(CampusPostAudience.specificDr),
        2,
      ),
      isFalse,
    );
  });
}
