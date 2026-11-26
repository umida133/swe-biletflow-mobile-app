/// Extracts a Campaign token from pasted text: a full link carrying the `c`
/// query parameter, or a raw `C1.…` token. Returns null if neither.
String? campaignTokenFromText(String text) {
  final value = text.trim();
  if (value.isEmpty) return null;
  if (value.startsWith('C1.') && !value.contains(RegExp(r'\s'))) return value;
  final uri = Uri.tryParse(value);
  if (uri == null || !uri.hasScheme) return null;
  final token = uri.queryParameters['c']?.trim();
  return token == null || token.isEmpty ? null : token;
}
