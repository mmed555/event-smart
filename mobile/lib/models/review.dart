import 'json.dart';

/// Who is being reviewed (schema REVIEWS: author_id, event_id or company_id,
/// rating_overall, quality_score, communication_score, value_score, comment).
///
/// - [event]: an attendee rates an event they attended (a ticket of theirs
///   for it is USED).
/// - [vendor]: an organizer rates the vendor of a COMPLETED service order;
///   these reviews make up the vendor's rating.
enum ReviewKind { event, vendor }

/// Ratings are whole stars, 1..5.
const minRating = 1;
const maxRating = 5;

/// Optional comment, at most this many characters.
const maxReviewComment = 500;

class Review {
  const Review({
    required this.id,
    required this.kind,
    required this.rating,
    required this.comment,
    required this.reviewerName,
    required this.createdAt,
    this.eventId,
    this.eventTitle,
    this.vendorId,
    this.serviceOrderId,
    this.qualityScore,
    this.punctualityScore,
    this.communicationScore,
    this.valueScore,
    this.reply,
  });

  final String id;
  final ReviewKind kind;

  /// REVIEWS.rating_overall, whole stars.
  final int rating;

  /// The detailed scores (web vendor reviews), when given.
  final double? qualityScore;
  final double? punctualityScore;
  final double? communicationScore;
  final double? valueScore;

  /// The vendor's public answer (web `vendorReply.text`).
  final String? reply;
  final String comment;
  final String reviewerName;
  final DateTime createdAt;
  final String? eventId;
  final String? eventTitle;
  final String? vendorId;
  final String? serviceOrderId;

  /// The same review with the vendor's public answer.
  Review withReply(String text) => Review(
        id: id,
        kind: kind,
        rating: rating,
        comment: comment,
        reviewerName: reviewerName,
        createdAt: createdAt,
        eventId: eventId,
        eventTitle: eventTitle,
        vendorId: vendorId,
        serviceOrderId: serviceOrderId,
        qualityScore: qualityScore,
        punctualityScore: punctualityScore,
        communicationScore: communicationScore,
        valueScore: valueScore,
        reply: text,
      );

  factory Review.fromJson(Map<String, dynamic> j) {
    final author = obj(j, ['author', 'reviewer']);
    final reply = pick(j, ['vendorReply', 'reply']);
    return Review(
      id: '${j['id']}',
      kind: pick(j, ['companyId', 'vendorId']) != null || '${j['kind'] ?? j['type']}'.toUpperCase() == 'VENDOR'
          ? ReviewKind.vendor
          : ReviewKind.event,
      rating: integer(j, ['ratingOverall', 'rating', 'qualityScore']).clamp(minRating, maxRating),
      comment: str(j, ['comment']),
      reviewerName: author.isNotEmpty
          ? '${author['organizationName'] ?? author['name'] ?? ''}'
          : str(j, ['reviewerName', 'organizerCompany', 'organizerName', 'authorName']),
      createdAt: date(j, ['createdAt', 'date']),
      eventId: pick(j, ['eventId'])?.toString(),
      eventTitle: optStr(j, ['eventTitle']),
      vendorId: pick(j, ['companyId', 'vendorId'])?.toString(),
      serviceOrderId: pick(j, ['serviceOrderId'])?.toString(),
      qualityScore: optDbl(j, ['qualityScore', 'qualityRating']),
      punctualityScore: optDbl(j, ['punctualityScore', 'punctualityRating']),
      communicationScore: optDbl(j, ['communicationScore', 'communicationRating']),
      valueScore: optDbl(j, ['valueScore', 'valueRating']),
      reply: reply is Map ? reply['text'] as String? : reply as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind == ReviewKind.vendor ? 'VENDOR' : 'EVENT',
        'ratingOverall': rating,
        'comment': comment,
        'reviewerName': reviewerName,
        'createdAt': createdAt.toIso8601String(),
        if (eventId != null) 'eventId': eventId,
        if (eventTitle != null) 'eventTitle': eventTitle,
        if (vendorId != null) 'vendorId': vendorId,
        if (serviceOrderId != null) 'serviceOrderId': serviceOrderId,
        if (qualityScore != null) 'qualityScore': qualityScore,
        if (punctualityScore != null) 'punctualityScore': punctualityScore,
        if (communicationScore != null) 'communicationScore': communicationScore,
        if (valueScore != null) 'valueScore': valueScore,
        if (reply != null) 'reply': reply,
      };
}

/// The four averages on the website's vendor reviews tab.
class ReviewScores {
  const ReviewScores({required this.quality, required this.punctuality, required this.communication, required this.value});
  final double quality;
  final double punctuality;
  final double communication;
  final double value;

  factory ReviewScores.fromJson(Map<String, dynamic> j) => ReviewScores(
        quality: dbl(j, ['quality', 'qualityScore']),
        punctuality: dbl(j, ['punctuality', 'punctualityScore']),
        communication: dbl(j, ['communication', 'communicationScore']),
        value: dbl(j, ['value', 'valueScore']),
      );
}

/// Average, count and recent reviews of an event or a vendor. For an event,
/// [mine] and [canReview] are about the signed-in attendee — decided by the
/// server.
class ReviewSummary {
  const ReviewSummary({
    required this.average,
    required this.count,
    required this.items,
    this.mine,
    this.canReview = false,
    this.scores,
  });

  /// Vendor reviews: the four averages (`scores` / `ratingBreakdown`), when
  /// the server sends them.
  final ReviewScores? scores;

  /// 0 when there are no reviews yet.
  final double average;
  final int count;

  /// Most recent first (the server may send only the latest ones).
  final List<Review> items;
  final Review? mine;
  final bool canReview;

  static const empty = ReviewSummary(average: 0, count: 0, items: []);

  /// Reads `{ average, count, items }` and also an event or company object
  /// that carries `rating` / `averageRating`, `reviewsCount` / `totalReviews`
  /// and `reviews` (`GET /events/:id`, `GET /companies/:id`).
  factory ReviewSummary.fromJson(Map<String, dynamic> j) {
    final items = objList(j, ['items', 'reviews']).map(Review.fromJson).toList();
    final mine = obj(j, ['mine', 'myReview']);
    return ReviewSummary(
      average: dbl(j, ['average', 'averageRating', 'rating']),
      count: integer(j, ['count', 'reviewsCount', 'totalReviews'], items.length),
      items: items,
      mine: mine.isEmpty ? null : Review.fromJson(mine),
      canReview: flag(j, ['canReview']),
      scores: () {
        final m = obj(j, ['scores', 'ratingBreakdown']);
        return m.isEmpty ? null : ReviewScores.fromJson(m);
      }(),
    );
  }

  /// [scores], else the averages of the listed reviews that carry them.
  ReviewScores? get dimensions {
    if (scores != null) return scores;
    double? avg(double? Function(Review) get) {
      final v = <double>[];
      for (final r in items) {
        final x = get(r);
        if (x != null) v.add(x);
      }
      return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
    }

    final q = avg((r) => r.qualityScore);
    final c = avg((r) => r.communicationScore);
    final v = avg((r) => r.valueScore);
    if (q == null && c == null && v == null) return null;
    final p = avg((r) => r.punctualityScore);
    return ReviewScores(quality: q ?? 0, punctuality: p ?? q ?? 0, communication: c ?? 0, value: v ?? 0);
  }
}
