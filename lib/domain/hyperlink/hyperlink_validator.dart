/// Result of validating a URL candidate for a spreadsheet hyperlink.
class HyperlinkValidationResult {
  final bool isValid;
  final String? errorMessage;
  final String? normalizedUrl;

  const HyperlinkValidationResult({
    required this.isValid,
    this.errorMessage,
    this.normalizedUrl,
  });

  factory HyperlinkValidationResult.valid(String normalizedUrl) =>
      HyperlinkValidationResult(isValid: true, normalizedUrl: normalizedUrl);

  factory HyperlinkValidationResult.invalid(String message) =>
      HyperlinkValidationResult(isValid: false, errorMessage: message);
}

/// Validates URLs for spreadsheet hyperlinks according to strict safety rules.
class HyperlinkValidator {
  const HyperlinkValidator._();

  /// Dangerous URL schemes that are strictly rejected to prevent script execution,
  /// local file disclosure, and arbitrary command launching.
  static const Set<String> _forbiddenSchemes = {
    'javascript',
    'data',
    'file',
    'vbscript',
    'about',
    'blob',
    'intent',
    'content',
    'ms-appx',
    'ms-appdata',
    'chrome',
    'resource',
  };

  /// Validates [input] URL string.
  ///
  /// Rules:
  /// 1. Must not be empty.
  /// 2. Must use either `http` or `https` scheme.
  /// 3. Rejects dangerous schemes (`javascript:`, `data:`, `file:`, etc.).
  /// 4. Must contain a valid host / domain name.
  /// 5. Cannot contain control characters or spaces.
  static HyperlinkValidationResult validate(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return HyperlinkValidationResult.invalid('URL cannot be empty.');
    }

    if (trimmed.contains(' ') ||
        trimmed.contains('\n') ||
        trimmed.contains('\r')) {
      return HyperlinkValidationResult.invalid(
        'URL cannot contain whitespace.',
      );
    }

    // Try parsing as URI
    final Uri? parsed;
    try {
      parsed = Uri.tryParse(trimmed);
    } catch (_) {
      return HyperlinkValidationResult.invalid(
        'The URL format is malformed or invalid.',
      );
    }

    if (parsed == null) {
      return HyperlinkValidationResult.invalid('The URL format is malformed.');
    }

    // Check scheme
    final scheme = parsed.scheme.toLowerCase();
    if (scheme.isEmpty) {
      return HyperlinkValidationResult.invalid(
        'Please include a valid web protocol (e.g. https:// or http://).',
      );
    }

    if (_forbiddenSchemes.contains(scheme)) {
      return HyperlinkValidationResult.invalid(
        'The "$scheme:" protocol is forbidden for security reasons.',
      );
    }

    if (scheme != 'http' && scheme != 'https') {
      return HyperlinkValidationResult.invalid(
        'Only web links with "https://" or "http://" are supported.',
      );
    }

    // Must have a non-empty host
    if (parsed.host.isEmpty) {
      return HyperlinkValidationResult.invalid(
        'The URL must contain a valid domain name or host address.',
      );
    }

    // Check host for minimum validity (e.g., must contain valid hostname characters)
    if (parsed.host.contains('/') || parsed.host.contains('\\')) {
      return HyperlinkValidationResult.invalid(
        'The host contains invalid characters.',
      );
    }

    return HyperlinkValidationResult.valid(trimmed);
  }

  /// Convenience boolean check.
  static bool isValidWebUrl(String input) => validate(input).isValid;
}
