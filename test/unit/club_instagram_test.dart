import 'package:college_buddy/features/communities/domain/club_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ClubModel Instagram URL helpers', () {
    test('normalizeInstagramUrl handles @handles, bare handles, and URLs', () {
      expect(ClubModel.normalizeInstagramUrl(null), isNull);
      expect(ClubModel.normalizeInstagramUrl('   '), isNull);
      expect(
        ClubModel.normalizeInstagramUrl('@acm.vnit'),
        'https://www.instagram.com/acm.vnit/',
      );
      expect(
        ClubModel.normalizeInstagramUrl('ivlabs_vnit'),
        'https://www.instagram.com/ivlabs_vnit/',
      );
      expect(
        ClubModel.normalizeInstagramUrl('instagram.com/acm.vnit'),
        'https://instagram.com/acm.vnit',
      );
      expect(
        ClubModel.normalizeInstagramUrl('http://instagram.com/acm.vnit'),
        'https://instagram.com/acm.vnit',
      );
      expect(
        ClubModel.normalizeInstagramUrl('https://www.instagram.com/acm.vnit/'),
        'https://www.instagram.com/acm.vnit/',
      );
    });

    test('normalizeInstagramUrl rejects spaces and non-Instagram URLs', () {
      expect(
        () => ClubModel.normalizeInstagramUrl('acm vnit'),
        throwsFormatException,
      );
      expect(
        () => ClubModel.normalizeInstagramUrl('https://example.com/acm'),
        throwsFormatException,
      );
    });

    test('ClubModel.fromJson and copyWith manage instagramUrl cleanly', () {
      final club = ClubModel.fromJson(const {
        'id': 'club-1',
        'name': 'ACM',
        'instagram_url': 'https://www.instagram.com/acm.vnit/',
        'status': 'active',
      });
      expect(club.hasInstagram, isTrue);
      expect(club.instagramUrl, 'https://www.instagram.com/acm.vnit/');

      final cleared = club.copyWith(instagramUrl: null);
      expect(cleared.hasInstagram, isFalse);
      expect(cleared.instagramUrl, isNull);
    });
  });
}
