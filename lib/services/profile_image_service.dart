
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileImageService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<String> uploadProfileImage(XFile image) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw const AuthException('Please log in first.');
    }

    // Read selected image.
    final bytes = await image.readAsBytes();

    if (bytes.isEmpty) {
      throw Exception('Selected image is empty.');
    }

    // Get image extension.
    String extension = image.name.split('.').last.toLowerCase();

    const allowedExtensions = ['jpg', 'jpeg', 'png', 'webp'];

    if (!allowedExtensions.contains(extension)) {
      throw Exception('Please select a JPG, PNG, or WEBP image.');
    }

    String contentType;

    if (extension == 'jpg' || extension == 'jpeg') {
      contentType = 'image/jpeg';
    } else if (extension == 'png') {
      contentType = 'image/png';
    } else {
      contentType = 'image/webp';
    }

    // Store image inside the user's own folder.
    final filePath =
        '${user.id}/avatar_${DateTime.now().millisecondsSinceEpoch}.$extension';

    await _supabase.storage
        .from('profile-avatars')
        .uploadBinary(
          filePath,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType,
          ),
        );

    // Generate public image URL.
    final imageUrl = _supabase.storage
        .from('profile-avatars')
        .getPublicUrl(filePath);

    // Save URL in profiles table.
    await _supabase
        .from('profiles')
        .update({'avatar_url': imageUrl})
        .eq('id', user.id);

    return imageUrl;
  }
}
