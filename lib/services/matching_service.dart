import '../models/post_model.dart';

class PostMatch {
  const PostMatch(this.post, this.score);

  final PostModel post;
  final double score;
}

class MatchingService {
  static const double threshold = 0.45;

  List<PostMatch> findMatches(PostModel candidate, Iterable<PostModel> posts) {
    final matches = <PostMatch>[];
    for (final post in posts) {
      if (post.id == candidate.id ||
          post.status != PostStatus.open ||
          post.type == candidate.type) {
        continue;
      }
      final score = scoreMatch(candidate, post);
      if (score >= threshold) matches.add(PostMatch(post, score));
    }
    matches.sort((a, b) => b.score.compareTo(a.score));
    return matches;
  }

  double scoreMatch(PostModel first, PostModel second) {
    final categoryScore =
        _normalize(first.category) == _normalize(second.category) ? 0.40 : 0.0;
    final firstLocation = _normalize(first.location);
    final secondLocation = _normalize(second.location);
    final locationScore = firstLocation == secondLocation
        ? 0.25
        : firstLocation.contains(secondLocation) ||
                secondLocation.contains(firstLocation)
            ? 0.18
            : _jaccard(first.location, second.location) * 0.15;
    final titleScore = _jaccard(first.title, second.title) * 0.25;
    final descriptionScore =
        _jaccard(first.description, second.description) * 0.10;
    return (categoryScore + locationScore + titleScore + descriptionScore)
        .clamp(0.0, 1.0);
  }

  double _jaccard(String first, String second) {
    final firstWords = _words(first);
    final secondWords = _words(second);
    if (firstWords.isEmpty && secondWords.isEmpty) return 0;
    final intersection = firstWords.intersection(secondWords).length;
    final union = firstWords.union(secondWords).length;
    return union == 0 ? 0 : intersection / union;
  }

  Set<String> _words(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .split(RegExp(r'\s+'))
      .where((word) => word.length > 1)
      .toSet();

  String _normalize(String value) => value.trim().toLowerCase();
}
