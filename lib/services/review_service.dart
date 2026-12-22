
import 'package:supabase_flutter/supabase_flutter.dart';

class ReviewService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get logged-in user's ID.
  String get _userId {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw const AuthException('Please log in first.');
    }

    return user.id;
  }

  // Submit a review.
  Future<void> submitReview({
    required String rideId,
    required String revieweeId,
    required int rating,
    String? comment,
  }) async {
    if (rating < 1 || rating > 5) {
      throw Exception('Rating must be between 1 and 5.');
    }

    if (revieweeId == _userId) {
      throw Exception('You cannot review yourself.');
    }

    final cleanComment = comment?.trim();

    if (cleanComment != null && cleanComment.length > 2000) {
      throw Exception('Review cannot exceed 2000 characters.');
    }

    await _supabase.from('reviews').insert({
      'ride_id': rideId,
      'reviewer_id': _userId,
      'reviewee_id': revieweeId,
      'rating': rating,
      'comment': cleanComment == null || cleanComment.isEmpty
          ? null
          : cleanComment,
    });
  }

  // Get all reviews received by a user.
  Future<List<Map<String, dynamic>>> getReviewsForProfile(
    String profileId,
  ) async {
    final response = await _supabase
        .from('reviews')
        .select('''
          id,
          ride_id,
          reviewer_id,
          reviewee_id,
          rating,
          comment,
          created_at,
          reviewer:profiles!reviews_reviewer_id_fkey(
            full_name,
            avatar_url
          )
        ''')
        .eq('reviewee_id', profileId)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // Check whether the logged-in user already reviewed
  // this particular person for this ride.
  Future<bool> hasReviewed({
    required String rideId,
    required String revieweeId,
  }) async {
    final response = await _supabase
        .from('reviews')
        .select('id')
        .eq('ride_id', rideId)
        .eq('reviewer_id', _userId)
        .eq('reviewee_id', revieweeId)
        .maybeSingle();

    return response != null;
  }

  // Get completed rides, reviews and average rating.
  Future<Map<String, dynamic>?> getTrustStats(
    String profileId,
  ) async {
    final response = await _supabase
        .from('profile_trust_stats')
        .select()
        .eq('profile_id', profileId)
        .maybeSingle();

    return response;
  }
}
