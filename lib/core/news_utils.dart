// ============================================================================
// مساعد الاستثمار Flutter - News Utilities
// Arabic text normalization, URL normalization, and news deduplication
// ============================================================================

import '../models/disclosure.dart';

/// Normalizes Arabic text for comparison:
/// - Trims whitespace, collapses multiple spaces
/// - Lowercases Latin characters
/// - Removes Arabic diacritics (tashkeel) and tatweel
/// - Normalizes hamza variants (أ إ آ → ا), ta marbuta (ة → ه), alif maqsura (ى → ي)
/// - Strips common punctuation and source suffixes (e.g. " - مباشر", " | اليوم السابع")
String normalizeArabicText(String input) {
  if (input.isEmpty) return '';

  String result = input.trim();

  // Collapse multiple spaces/newlines/tabs
  result = result.replaceAll(RegExp(r'\s+'), ' ');

  // Lowercase Latin characters
  result = result.replaceAllMapped(RegExp(r'[A-Za-z]'), (m) => m.group(0)!.toLowerCase());

  // Remove Arabic diacritics (tashkeel) and tatweel
  result = result.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '');

  // Normalize hamza variants: أ إ آ → ا
  result = result.replaceAll(RegExp(r'[\u0623\u0625\u0622]'), '\u0627');

  // Normalize ta marbuta: ة → ه
  result = result.replaceAll('\u0629', '\u0647');

  // Normalize alif maqsura: ى → ي
  result = result.replaceAll('\u0649', '\u064A');

  // Strip common source suffixes BEFORE punctuation removal so that the
  // " - source" / " | source" separators are still present.
  result = result.replaceAll(
    RegExp(
      r'\s*[-|]\s*(مباشر|اليوم السابع|مصراوي|المال|البورصة|الاقتصاد|الشروق|الوطن|الدستور|بوابة|فيتو|صدى البلد|مصر الآن|الوفد|الجمهورية|الأهرام|أخبار اليوم|اليوم|الخليج|الشرق الأوسط|الرياض|عكاظ|سبق|عاجل)\s*$',
      caseSensitive: false,
    ),
    '',
  );

  // Strip common Arabic/Latin punctuation
  result = result.replaceAll(RegExp(r"""[،؛؟\.!\?\:\-\(\)\[\]\{\}"'«»|]"""), ' ');

  // Collapse spaces again after stripping
  result = result.replaceAll(RegExp(r'\s+'), ' ').trim();

  return result;
}

/// Normalizes a news URL for comparison:
/// - Strips query parameters (utm_*, fbclid, etc.)
/// - Strips fragments (#...)
/// - Strips trailing slashes
/// - Removes http/https/www. prefix
String normalizeNewsUrl(String? url) {
  if (url == null || url.isEmpty) return '';

  String result = url.trim().toLowerCase();

  // Strip fragment, then query string.
  final hashIndex = result.indexOf('#');
  if (hashIndex >= 0) result = result.substring(0, hashIndex);
  final queryIndex = result.indexOf('?');
  if (queryIndex >= 0) result = result.substring(0, queryIndex);

  // Remove scheme and leading www.
  result = result.replaceAll(RegExp(r'^https?://'), '');
  result = result.replaceAll(RegExp(r'^www\.'), '');

  // Remove any trailing slashes.
  result = result.replaceAll(RegExp(r'/+$'), '');

  return result;
}

/// Calculates Jaccard similarity between two token sets (0.0 to 1.0)
double _jaccardSimilarity(Set<String> a, Set<String> b) {
  if (a.isEmpty && b.isEmpty) return 1.0;
  if (a.isEmpty || b.isEmpty) return 0.0;

  final intersection = a.intersection(b).length;
  final union = a.union(b).length;
  return intersection / union;
}

/// Tokenizes Arabic text into words for similarity comparison
Set<String> _tokenizeArabic(String text) {
  final normalized = normalizeArabicText(text);
  // Split on spaces and filter out very short tokens
  return normalized.split(' ').where((t) => t.length >= 2).toSet();
}

/// Deduplicates a list of news items.
/// Preserves newest/highest-importance order.
/// Deduplicates if:
///   a) normalized URL matches (when non-empty), OR
///   b) normalized title matches, OR
///   c) normalized title prefix (first 55 chars) matches, OR
///   d) high token Jaccard similarity (>= 0.80) between two Arabic titles.
List<Map<String, dynamic>> deduplicateNews(List<dynamic> rawItems) {
  if (rawItems.isEmpty) return [];

  final result = <Map<String, dynamic>>[];
  final seenUrls = <String>{};
  final seenTitles = <String>{};
  final seenPrefixes = <String>{};
  final seenTokens = <Set<String>>[];

  for (final item in rawItems) {
    if (item is! Map) continue;

    final map = Map<String, dynamic>.from(item);

    // Get and normalize URL
    final rawUrl = map['url']?.toString() ?? map['link']?.toString() ?? '';
    final normUrl = normalizeNewsUrl(rawUrl);

    // Get and normalize title
    final rawTitle = map['title']?.toString() ??
        map['headline']?.toString() ??
        map['subject']?.toString() ??
        '';
    final normTitle = normalizeArabicText(rawTitle);

    // Skip unusable rows that carry neither a title nor a URL.
    if (normTitle.isEmpty && normUrl.isEmpty) continue;

    // Get title prefix (first 55 chars of normalized title)
    final titlePrefix = normTitle.length > 55 ? normTitle.substring(0, 55) : normTitle;

    // Get tokens for Jaccard similarity
    final tokens = _tokenizeArabic(rawTitle);

    // Check for duplicates
    bool isDuplicate = false;

    // a) URL match
    if (normUrl.isNotEmpty && seenUrls.contains(normUrl)) {
      isDuplicate = true;
    }

    // b) Exact title match
    if (!isDuplicate && normTitle.isNotEmpty && seenTitles.contains(normTitle)) {
      isDuplicate = true;
    }

    // c) Title prefix match (for truncated duplicates)
    if (!isDuplicate && titlePrefix.isNotEmpty && seenPrefixes.contains(titlePrefix)) {
      isDuplicate = true;
    }

    // d) High Jaccard similarity (>= 0.80).
    // Only applied when both titles have enough meaningful tokens, otherwise
    // short headlines that merely share a generic word (e.g. "خبر") would be
    // wrongly collapsed.
    if (!isDuplicate && tokens.length >= 3) {
      for (final existingTokens in seenTokens) {
        if (existingTokens.length < 3) continue;
        final sim = _jaccardSimilarity(tokens, existingTokens);
        if (sim >= 0.80) {
          isDuplicate = true;
          break;
        }
      }
    }

    if (!isDuplicate) {
      result.add(map);
      if (normUrl.isNotEmpty) seenUrls.add(normUrl);
      if (normTitle.isNotEmpty) seenTitles.add(normTitle);
      if (titlePrefix.isNotEmpty) seenPrefixes.add(titlePrefix);
      if (tokens.isNotEmpty) seenTokens.add(tokens);
    }
  }

  return result;
}

/// Formats a date string into a clean relative Arabic time
/// e.g. "منذ 15 دقيقة", "منذ ساعتين", "منذ 3 أيام", "منذ أسبوع"
String formatRelativeTimeArabic(String? dateString) {
  if (dateString == null || dateString.isEmpty) return '';

  try {
    final date = DateTime.parse(dateString);
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return 'الآن';
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} ساعة';
    if (diff.inDays <= 10) return 'منذ ${diff.inDays} يوم';
    if (diff.inDays < 30) return 'منذ ${(diff.inDays / 7).floor()} أسبوع';
    if (diff.inDays < 365) return 'منذ ${(diff.inDays / 30).floor()} شهر';
    return 'منذ ${(diff.inDays / 365).floor()} سنة';
  } catch (_) {
    return '';
  }
}

/// Formats a date string into a clean relative English time
/// e.g. "15 min ago", "2 hours ago", "3 days ago", "1 week ago"
String formatRelativeTimeEnglish(String? dateString) {
  if (dateString == null || dateString.isEmpty) return '';

  try {
    final date = DateTime.parse(dateString);
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} hours ago';
    if (diff.inDays <= 10) return '${diff.inDays} days ago';
    if (diff.inDays < 30) return '${(diff.inDays / 7).floor()} weeks ago';
    if (diff.inDays < 365) return '${(diff.inDays / 30).floor()} months ago';
    return '${(diff.inDays / 365).floor()} years ago';
  } catch (_) {
    return '';
  }
}

/// Checks if a news item matches a category based on keywords
bool newsMatchesCategory(Map<String, dynamic> item, String category) {
  final title = (item['title'] ?? item['headline'] ?? '').toString();
  final summary = (item['summary'] ?? item['description'] ?? '').toString();
  final source = (item['source'] ?? '').toString();
  final categoryField = (item['category'] ?? '').toString();

  final text = '$title $summary $source $categoryField'.toLowerCase();

  switch (category) {
    case 'البورصة المصرية':
      return RegExp(r'(بورصة|أسهم|إيجي إكس|egx|egx30|سهم|تداول|مؤشر|سوق المال|المصرية|egx70|egx100)').hasMatch(text);
    case 'الاقتصاد الكلي':
      return RegExp(r'(تضخم|فائدة|مركزي|اقتصاد|صندوق النقد|بنك|سياسة نقدية|نقدي|عجز|موازنة|دين|نواتج|ناتج محلي|gdp|inflation|interest|central bank)').hasMatch(text);
    case 'الذهب والعملات':
      return RegExp(r'(ذهب|دولار|عملات|صرف|فضة|عيار|ذهب|سعر صرف|عملة|ذهب|عملات|forex|currency|gold|silver)').hasMatch(text);
    case 'الكل':
    default:
      return true;
  }
}

/// Deduplicates a list of CompanyDisclosure items by symbol + normalized title + date
List<CompanyDisclosure> deduplicateDisclosures(List<CompanyDisclosure> disclosures) {
  if (disclosures.isEmpty) return [];

  final result = <CompanyDisclosure>[];
  final seen = <String>{};

  for (final d in disclosures) {
    final normTitle = normalizeArabicText(d.title);
    final key = '${d.symbol}|$normTitle|${d.date.day}/${d.date.month}/${d.date.year}';

    if (!seen.contains(key)) {
      seen.add(key);
      result.add(d);
    }
  }

  return result;
}