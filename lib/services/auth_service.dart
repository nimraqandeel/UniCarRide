
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/student.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Only Air University student emails are accepted.
  bool isUniversityEmail(String email) {
    final normalizedEmail = email.trim().toLowerCase();

    return RegExp(
      r'^[a-z0-9._%+-]+@students\.au\.edu\.pk$',
    ).hasMatch(normalizedEmail);
  }

  // Normalize Pakistani mobile numbers.
  String normalizePakistaniPhone(String phone) {
    String number = phone.replaceAll(RegExp(r'[\s-()]'), '');

    if (number.startsWith('+92')) {
      number = number.substring(3);
    } else if (number.startsWith('0092')) {
      number = number.substring(4);
    } else if (number.startsWith('92')) {
      number = number.substring(2);
    }

    if (number.startsWith('0')) {
      number = number.substring(1);
    }

    return '+92$number';
  }

  String? validatePakistaniPhone(String? phone) {
    if (phone == null || phone.trim().isEmpty) {
      return 'Please enter your phone number.';
    }

    final normalized = normalizePakistaniPhone(phone);

    if (!RegExp(r'^\+923\d{9}$').hasMatch(normalized)) {
      return 'Enter a valid Pakistani mobile number, e.g. +92 300 1234567.';
    }

    return null;
  }

  // STUDENT REGISTRATION
  Future<AuthResponse> registerStudent({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    String university = 'Air University Islamabad',
  }) async {
    final cleanName = fullName.trim();
    final cleanEmail = email.trim().toLowerCase();
    final phoneError = validatePakistaniPhone(phone);

    if (cleanName.isEmpty) {
      throw const AuthException('Please enter your full name.');
    }

    if (!isUniversityEmail(cleanEmail)) {
      throw const AuthException(
        'Please use your Air University student email ending in @students.au.edu.pk.',
      );
    }

    if (password.length < 8) {
      throw const AuthException(
        'Password must contain at least 8 characters.',
      );
    }

    if (phoneError != null) {
      throw AuthException(phoneError);
    }

    return await _supabase.auth.signUp(
      email: cleanEmail,
      password: password,
      data: {
        'full_name': cleanName,
        'phone': normalizePakistaniPhone(phone),
        'university': university,
        'university_email': cleanEmail,
      },
    );
  }

  // RESEND CONFIRMATION EMAIL
  Future<void> resendConfirmationEmail(String email) async {
    final cleanEmail = email.trim().toLowerCase();

    if (!isUniversityEmail(cleanEmail)) {
      throw const AuthException(
        'Use your @students.au.edu.pk email address.',
      );
    }

    await _supabase.auth.resend(
      type: OtpType.signup,
      email: cleanEmail,
    );
  }

  // STUDENT LOGIN
  Future<AuthResponse> loginStudent({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();

    if (!isUniversityEmail(cleanEmail)) {
      throw const AuthException(
        'Please enter your Air University student email.',
      );
    }

    if (password.isEmpty) {
      throw const AuthException('Please enter your password.');
    }

    return await _supabase.auth.signInWithPassword(
      email: cleanEmail,
      password: password,
    );
  }

  // GET CURRENT STUDENT
  Future<Student?> getCurrentStudent() async {
    final user = _supabase.auth.currentUser;

    if (user == null) return null;

    final response = await _supabase
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (response == null) return null;

    return Student.fromJson(response);
  }

  // GET CURRENT PROFILE
  Future<Map<String, dynamic>?> getCurrentProfile() async {
    final user = _supabase.auth.currentUser;

    if (user == null) return null;

    return await _supabase
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();
  }

  // UPDATE CURRENT PROFILE
  Future<void> updateCurrentProfile({
    required String fullName,
    required String phone,
    required String university,
  }) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw const AuthException('Please log in first.');
    }

    final cleanName = fullName.trim();
    final cleanUniversity = university.trim();
    final phoneError = validatePakistaniPhone(phone);

    if (cleanName.isEmpty) {
      throw const AuthException('Please enter your full name.');
    }

    if (phoneError != null) {
      throw AuthException(phoneError);
    }

    await _supabase.from('profiles').update({
      'full_name': cleanName,
      'phone': normalizePakistaniPhone(phone),
      'university': cleanUniversity,
    }).eq('id', user.id);
  }

  // LOGOUT
  Future<void> logout() async {
    await _supabase.auth.signOut();
  }

  bool get isLoggedIn =>
      _supabase.auth.currentSession != null;

  User? get currentUser =>
      _supabase.auth.currentUser;

  Stream<AuthState> get authStateChanges =>
      _supabase.auth.onAuthStateChange;
}
