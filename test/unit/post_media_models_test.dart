import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:college_buddy/features/communities/domain/club_model.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';

void main() {
  group('PostAttachment', () {
    test('detects types and formats file size', () {
      const pdf = PostAttachment(
        name: 'Timetable.PDF',
        url: 'https://example.com/t.pdf',
        mimeType: 'application/pdf',
        sizeBytes: 2048,
      );
      expect(pdf.extension, 'pdf');
      expect(pdf.isPdf, isTrue);
      expect(pdf.isImage, isFalse);
      expect(pdf.formattedSize, '2.0 KB');

      const img = PostAttachment(
        name: 'flyer.webp',
        url: 'https://example.com/f.webp',
        sizeBytes: 2 * 1024 * 1024,
      );
      expect(img.isImage, isTrue);
      expect(img.formattedSize, '2.0 MB');

      const video = PostAttachment(
        name: 'practice.mp4',
        url: 'https://example.com/practice.mp4',
      );
      expect(video.isVideo, isTrue);
      expect(video.isImage, isFalse);
      expect(inferMimeTypeFromName(video.name), 'video/mp4');
    });

    test('parseList skips entries without urls', () {
      final parsed = PostAttachment.parseList([
        {'name': 'Valid.pdf', 'url': 'https://a.com/v.pdf', 'size_bytes': 512},
        {'name': 'Broken.pdf', 'url': ''},
        'not-a-map',
      ]);
      expect(parsed, hasLength(1));
      expect(parsed.first.name, 'Valid.pdf');
      expect(parsed.first.sizeBytes, 512);
    });
  });

  group('PostLink', () {
    test('normalizes missing scheme and resolves display title', () {
      const bare = PostLink(url: 'forms.gle/abc123');
      expect(bare.normalizedUrl, 'https://forms.gle/abc123');
      expect(bare.displayTitle, 'forms.gle');

      const labeled = PostLink(
        url: 'https://www.vnit.ac.in/notices',
        label: 'Official Notice',
      );
      expect(labeled.normalizedUrl, 'https://www.vnit.ac.in/notices');
      expect(labeled.displayTitle, 'Official Notice');
      expect(labeled.hostLabel, 'vnit.ac.in');
    });
  });

  group('decodeDataUriBytes', () {
    test('decodes base64 data URI and returns null for http URLs', () {
      final raw = Uint8List.fromList([1, 2, 3, 4]);
      final dataUri = 'data:image/png;base64,${base64Encode(raw)}';
      expect(decodeDataUriBytes(dataUri), equals(raw));
      expect(decodeDataUriBytes('https://example.com/a.png'), isNull);
    });
  });

  group('GroupPostModel media serialization', () {
    test('parses and serializes imageUrls, attachments, and links', () {
      final json = {
        'id': 'gp-1',
        'author_id': 'u-1',
        'group_type': 'class',
        'class_id': 'cls-1',
        'title': 'Lab Manual',
        'body': 'Check https://vnit.ac.in for updates.',
        'image_urls': ['https://img.test/1.jpg'],
        'attachments': [
          {
            'name': 'Lab1.pdf',
            'url': 'https://files.test/lab1.pdf',
            'mime_type': 'application/pdf',
            'size_bytes': 1024,
          },
        ],
        'links': [
          {'url': 'https://forms.gle/xyz', 'label': 'Attendance Form'},
        ],
        'is_approved': true,
        'created_at': '2026-10-16T10:00:00.000Z',
        'profiles': {'full_name': 'CR Name'},
      };

      final model = GroupPostModel.fromJson(json);
      expect(model.imageUrls, ['https://img.test/1.jpg']);
      expect(model.attachments.single.name, 'Lab1.pdf');
      expect(model.links.single.displayTitle, 'Attendance Form');
      expect(model.authorName, 'CR Name');

      final insert = model.toInsertJson();
      expect(insert['image_urls'], ['https://img.test/1.jpg']);
      expect((insert['attachments'] as List).length, 1);
      expect((insert['links'] as List).length, 1);
    });
  });

  group('CampusPostModel & ClubModel media fields', () {
    test('CampusPostModel serializes attachments and links', () {
      final post = CampusPostModel(
        id: 'cp-1',
        authorId: 'u-1',
        kind: PostKind.event,
        title: 'Hackathon',
        body: 'Details inside',
        posterUrl: 'https://img.test/poster.png',
        attachments: const [
          PostAttachment(name: 'Rulebook.pdf', url: 'https://files.test/r.pdf'),
        ],
        links: const [
          PostLink(url: 'https://acm.vnit.ac.in', label: 'Register'),
        ],
        createdAt: DateTime.utc(2026, 10, 20),
      );

      final insert = post.toInsertJson();
      expect(insert['poster_url'], 'https://img.test/poster.png');
      expect((insert['attachments'] as List).single['name'], 'Rulebook.pdf');
      expect((insert['links'] as List).single['label'], 'Register');

      final copied = post.copyWith(links: const []);
      expect(copied.links, isEmpty);
      expect(copied.attachments, hasLength(1));
    });

    test('CampusPostModel preserves its selected audience', () {
      final post = CampusPostModel(
        id: 'cp-audience',
        authorId: 'sc-1',
        audience: CampusPostAudience.secondYear,
        kind: PostKind.notice,
        title: 'Second-year notice',
        body: 'Details inside',
        createdAt: DateTime.utc(2026, 10, 20),
      );

      expect(post.toInsertJson()['audience'], 'year_2');
      expect(
        post.copyWith(audience: CampusPostAudience.departmentCouncil).audience,
        CampusPostAudience.departmentCouncil,
      );

      final parsed = CampusPostModel.fromJson({
        'id': 'cp-audience',
        'author_id': 'sc-1',
        'audience': 'department_council',
        'kind': 'notice',
        'title': 'Council notice',
        'body': 'Details inside',
        'created_at': '2026-10-20T10:00:00.000Z',
      });
      expect(parsed.audience, CampusPostAudience.departmentCouncil);

      final drPost = CampusPostModel(
        id: 'cp-dr-audience',
        authorId: 'sc-1',
        audience: CampusPostAudience.specificDr,
        audienceTargetIds: const ['dr-user-1', 'adr-user-2'],
        kind: PostKind.notice,
        title: 'DR update',
        body: 'Details inside',
        createdAt: DateTime.utc(2026, 10, 20),
      );
      expect(drPost.toInsertJson()['audience_target_ids'],
          ['dr-user-1', 'adr-user-2']);
      expect(
        drPost.copyWith(
          audience: CampusPostAudience.everyone,
          audienceTargetIds: const [],
        ).audienceTargetIds,
        isEmpty,
      );
      expect(
        CampusPostModel.fromJson({
          'id': 'cp-dr-audience',
          'author_id': 'sc-1',
          'audience': 'specific_dr',
          'audience_target_ids': ['dr-user-1', 'adr-user-2'],
          'kind': 'notice',
          'title': 'DR update',
          'body': 'Details inside',
          'created_at': '2026-10-20T10:00:00.000Z',
        }).audienceTargetIds,
        ['dr-user-1', 'adr-user-2'],
      );
      expect(
        CampusPostModel.fromJson({
          'id': 'cp-legacy',
          'author_id': 'sc-1',
          'kind': 'notice',
          'title': 'Legacy notice',
          'body': 'Details inside',
          'created_at': '2026-10-20T10:00:00.000Z',
        }).audience,
        CampusPostAudience.everyone,
      );
    });

    test('ClubModel parses coverUrl and updates via copyWith', () {
      final club = ClubModel.fromJson({
        'id': 'club-1',
        'name': 'ACM VNIT',
        'logo_url': 'https://img.test/logo.png',
        'cover_url': 'https://img.test/cover.png',
        'status': 'active',
      });

      expect(club.coverUrl, 'https://img.test/cover.png');
      final updated = club.copyWith(coverUrl: 'https://img.test/new_cover.png');
      expect(updated.coverUrl, 'https://img.test/new_cover.png');
      expect(updated.logoUrl, 'https://img.test/logo.png');
    });
  });
}
