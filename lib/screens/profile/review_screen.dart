
import 'package:flutter/material.dart';

import '../../services/review_service.dart';

class ReviewScreen extends StatefulWidget {
  final String rideId;
  final String revieweeId;
  final String revieweeName;

  const ReviewScreen({
    super.key,
    required this.rideId,
    required this.revieweeId,
    required this.revieweeName,
  });

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  final ReviewService _reviewService = ReviewService();
  final TextEditingController _commentController =
      TextEditingController();

  static const Color _background = Color(0xFF10121D);
  static const Color _card = Color(0xFF1B1E2D);
  static const Color _cyan = Color(0xFF35D6F5);
  static const Color _border = Color(0xFF303448);

  int _rating = 5;
  bool _isSubmitting = false;

  Future<void> _submitReview() async {
    if (_isSubmitting) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      await _reviewService.submitReview(
        rideId: widget.rideId,
        revieweeId: widget.revieweeId,
        rating: _rating,
        comment: _commentController.text,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Review submitted successfully!'),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to submit review: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Widget _ratingStars() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (index) {
        final starNumber = index + 1;

        return Expanded(
          child: IconButton(
            onPressed: _isSubmitting
                ? null
                : () {
                    setState(() {
                      _rating = starNumber;
                    });
                  },
            tooltip: 'Rate $starNumber stars',
            padding: const EdgeInsets.symmetric(vertical: 10),
            icon: Icon(
              starNumber <= _rating
                  ? Icons.star_rounded
                  : Icons.star_outline_rounded,
              color: Colors.amber,
              size: 42,
            ),
          ),
        );
      }),
    );
  }

  String _ratingDescription() {
    switch (_rating) {
      case 1:
        return 'Poor';
      case 2:
        return 'Below Average';
      case 3:
        return 'Good';
      case 4:
        return 'Very Good';
      case 5:
        return 'Excellent';
      default:
        return 'Excellent';
    }
  }

  Widget _ratingCard({bool desktop = false}) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(desktop ? 30 : 20),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.star_rounded,
            color: Colors.amber,
            size: 42,
          ),
          const SizedBox(height: 12),
          const Text(
            'Your Rating',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Tap a star to select your rating.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white70,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 18),
          _ratingStars(),
          const SizedBox(height: 10),
          Text(
            '$_rating out of 5 stars',
            style: const TextStyle(
              color: _cyan,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _ratingDescription(),
            style: const TextStyle(
              color: Colors.amber,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _commentCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.edit_note_rounded,
                color: _cyan,
                size: 25,
              ),
              SizedBox(width: 10),
              Text(
                'Write Your Experience',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          const Text(
            'Share feedback about your ride experience.',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _commentController,
            enabled: !_isSubmitting,
            maxLines: 7,
            minLines: 7,
            maxLength: 2000,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Share your feedback about this ride...',
              hintStyle: const TextStyle(
                color: Colors.white38,
                fontSize: 14,
              ),
              filled: true,
              fillColor: _background,
              alignLabelWithHint: true,
              counterStyle: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
              ),
              contentPadding: const EdgeInsets.all(18),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: _cyan,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _submitButton() {
    return SizedBox(
      height: 56,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isSubmitting ? null : _submitReview,
        style: ElevatedButton.styleFrom(
          backgroundColor: _cyan,
          foregroundColor: Colors.black,
          disabledBackgroundColor:
              _cyan.withValues(alpha: 0.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          elevation: 0,
        ),
        child: _isSubmitting
            ? const SizedBox(
                height: 23,
                width: 23,
                child: CircularProgressIndicator(
                  color: Colors.black,
                  strokeWidth: 2,
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.send_rounded, size: 19),
                  SizedBox(width: 9),
                  Text(
                    'Submit Review',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _introCard({bool desktop = false}) {
    return Container(
      padding: EdgeInsets.all(desktop ? 28 : 20),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: _cyan.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.rate_review_rounded,
              size: 38,
              color: _cyan,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Rate Your Ride Experience',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: desktop ? 23 : 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'How was your experience with '
            '${widget.revieweeName}?',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _desktopContent() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Column(
            children: [
              _introCard(desktop: true),
              const SizedBox(height: 22),
              _ratingCard(desktop: true),
            ],
          ),
        ),
        const SizedBox(width: 26),
        Expanded(
          flex: 7,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _commentCard(),
              const SizedBox(height: 22),
              Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  width: 250,
                  child: _submitButton(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _compactContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _introCard(),
        const SizedBox(height: 18),
        _ratingCard(),
        const SizedBox(height: 18),
        _commentCard(),
        const SizedBox(height: 22),
        _submitButton(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Write a Review'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = constraints.maxWidth >= 950;

          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 32 : 16,
              vertical: isDesktop ? 30 : 15,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 1200,
                ),
                child: isDesktop
                    ? _desktopContent()
                    : _compactContent(),
              ),
            ),
          );
        },
      ),
    );
  }
}
