
import 'location.dart';

class RideStopDraft {
  final RideLocation location;
  final String stopType;
  final DateTime scheduledAt;

  const RideStopDraft({
    required this.location,
    required this.stopType,
    required this.scheduledAt,
  });
}
