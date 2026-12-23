abstract final class InviteCodeValidator {
  static const int codeLength = 6;
  static const String allowedAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final RegExp _allowedPattern = RegExp(
    r'^[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{6}$',
  );
  static final RegExp _confusingCharsPattern = RegExp(r'[0O1I]');
  static final RegExp _alphanumericPattern = RegExp(r'^[A-Z0-9]+$');

  static String normalize(String raw) {
    return raw.replaceAll(RegExp(r'[\s-]+'), '').toUpperCase();
  }

  static String? validate(String raw) {
    final normalized = normalize(raw);
    if (normalized.isEmpty) {
      return 'Enter your partner’s 6-character invite code.';
    }
    if (normalized.length != codeLength) {
      return 'Invite codes must be 6 characters long.';
    }
    if (!_alphanumericPattern.hasMatch(normalized)) {
      return 'Use only letters and numbers (A–Z, 2–9).';
    }
    if (_confusingCharsPattern.hasMatch(normalized)) {
      return 'Invite codes never use 0, O, 1, or I. Please double-check.';
    }
    if (!_allowedPattern.hasMatch(normalized)) {
      return 'That invite code format looks invalid.';
    }
    return null;
  }

  static bool isValid(String raw) => validate(raw) == null;
}
