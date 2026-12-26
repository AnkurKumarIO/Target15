import '../../core/models/post_attachment.dart';
import '../communities/domain/group_post_model.dart';
import '../main_page/domain/campus_post_model.dart';

/// Each word can match a different field. Symbols in filenames are literal.
class FeedTerms {
  FeedTerms(String query)
      : words = query.trim().toLowerCase().split(RegExp(r'\s+'));
  final List<String> words;
  bool matches(Iterable<String?> fields) {
    final text = fields.whereType<String>().join(' ').toLowerCase();
    return words.every(text.contains);
  }

  Iterable<String?> _media(
      List<PostAttachment> files, List<PostLink> links) sync* {
    for (final file in files) {
      yield file.name;
    }
    for (final link in links) {
      yield link.label;
      yield link.url;
    }
  }

  bool campus(CampusPostModel p) => matches([
        p.title,
        p.body,
        p.authorName,
        p.authorRole,
        p.authorContext,
        p.venue,
        p.clubName,
        p.kind.name,
        ..._media(p.attachments, p.links),
      ]);

  bool group(GroupPostModel p) => matches([
        p.title,
        p.body,
        p.authorName,
        p.authorRole,
        p.authorContext,
        ..._media(p.attachments, p.links),
      ]);
}
