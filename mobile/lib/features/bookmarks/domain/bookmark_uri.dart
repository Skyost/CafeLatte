/// Parses a link typed by the teacher, accepting only HTTP and HTTPS addresses without credentials.
Uri? bookmarkUri(String text) {
  final Uri? uri = Uri.tryParse(text.trim());
  return uri != null && {'https', 'http'}.contains(uri.scheme) && uri.host.isNotEmpty && uri.userInfo.isEmpty && text.trim().length <= 4096 ? uri : null;
}
