
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/emergency_contact.dart';

class EmergencyContactService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw const AuthException('Please log in first.');
    }

    return user.id;
  }

  // Get logged-in user's emergency contacts.
  Future<List<EmergencyContact>> getContacts() async {
    final response = await _client
        .from('emergency_contacts')
        .select()
        .eq('user_id', _userId)
        .order('is_primary', ascending: false)
        .order('created_at', ascending: true);

    return (response as List)
        .map(
          (item) => EmergencyContact.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  // Add a new emergency contact.
  Future<void> addContact({
    required String contactName,
    required String phoneNumber,
    String? relationship,
    bool isPrimary = false,
  }) async {
    final cleanName = contactName.trim();
    final cleanPhone = phoneNumber.trim();

    if (cleanName.isEmpty) {
      throw Exception('Please enter the contact name.');
    }

    if (cleanPhone.isEmpty) {
      throw Exception('Please enter the phone number.');
    }

    await _client.from('emergency_contacts').insert({
      'user_id': _userId,
      'contact_name': cleanName,
      'phone_number': cleanPhone,
      'relationship': relationship?.trim(),
      'is_primary': isPrimary,
    });
  }

  // Update an emergency contact.
  Future<void> updateContact({
    required String contactId,
    required String contactName,
    required String phoneNumber,
    String? relationship,
    required bool isPrimary,
  }) async {
    final cleanName = contactName.trim();
    final cleanPhone = phoneNumber.trim();

    if (cleanName.isEmpty || cleanPhone.isEmpty) {
      throw Exception('Name and phone number are required.');
    }

    await _client
        .from('emergency_contacts')
        .update({
          'contact_name': cleanName,
          'phone_number': cleanPhone,
          'relationship': relationship?.trim(),
          'is_primary': isPrimary,
        })
        .eq('id', contactId)
        .eq('user_id', _userId);
  }

  // Delete an emergency contact.
  Future<void> deleteContact(String contactId) async {
    await _client
        .from('emergency_contacts')
        .delete()
        .eq('id', contactId)
        .eq('user_id', _userId);
  }
}
