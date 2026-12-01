/// Merges [queryParameters] into the query string of [url].
///
/// Null values are ignored, iterable values become repeated parameters and any
/// other value is converted to its string representation. Existing query
/// parameters already present in [url] are preserved.
String mergeUrlWithQuery(String url, Map<String, dynamic>? queryParameters) {
  if (queryParameters == null || queryParameters.isEmpty) {
    return url;
  }

  final Uri uri = Uri.parse(url);
  final Map<String, List<String>> merged = <String, List<String>>{
    for (final MapEntry<String, List<String>> entry
        in uri.queryParametersAll.entries)
      entry.key: List<String>.of(entry.value),
  };

  queryParameters.forEach((String key, dynamic value) {
    if (value == null) {
      return;
    }
    if (value is Iterable) {
      merged[key] = value
          .where((dynamic item) => item != null)
          .map((dynamic item) => item.toString())
          .toList();
    } else {
      merged[key] = <String>[value.toString()];
    }
  });

  return uri.replace(queryParameters: merged).toString();
}
