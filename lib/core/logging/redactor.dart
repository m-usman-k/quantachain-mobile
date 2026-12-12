/// Redacts sensitive values from log output (spec §9.3).
class Redactor {
  const Redactor._();

  static final RegExp _email = RegExp(
    r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}',
  );
  static final RegExp _encodedEmail = RegExp(
    r'[A-Za-z0-9._+\-]+%40[A-Za-z0-9.\-]+\.[A-Za-z]{2,}',
  );
  static final RegExp _bearer = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _jwt = RegExp(
    r'eyJ[A-Za-z0-9_\-]+\.[A-Za-z0-9_\-]+\.[A-Za-z0-9_\-]+',
  );
  static final RegExp _keyValue = RegExp(
    r'''(password|passwd|secret|api[_-]?key|apikey|token|access_token|refresh_token|authorization|mfa[_-]?code|otp|code)(["']?\s*[:=]\s*["']?)([^\s,"'&}]+)''',
    caseSensitive: false,
  );
  static final RegExp _evmAddress = RegExp(r'\b0x[a-fA-F0-9]{40}\b');
  static final RegExp _btcAddress = RegExp(
    r'\b(bc1[a-z0-9]{20,70}|[13][a-km-zA-HJ-NP-Z1-9]{25,34})\b',
  );

  /// Keeps first 6 and last 4 characters of an address.
  static String maskAddress(String a) => a.length <= 10
      ? a
      : '${a.substring(0, 6)}...${a.substring(a.length - 4)}';

  static String redact(String input) {
    var out = input;
    out = out.replaceAll(_bearer, 'Bearer [REDACTED]');
    out = out.replaceAll(_jwt, '[REDACTED_JWT]');
    out = out.replaceAllMapped(_keyValue, (m) => '${m[1]}${m[2]}[REDACTED]');
    out = out.replaceAll(_email, '[REDACTED_EMAIL]');
    out = out.replaceAll(_encodedEmail, '[REDACTED_EMAIL]');
    out = out.replaceAllMapped(_evmAddress, (m) => maskAddress(m[0]!));
    out = out.replaceAllMapped(_btcAddress, (m) => maskAddress(m[0]!));
    return out;
  }
}
