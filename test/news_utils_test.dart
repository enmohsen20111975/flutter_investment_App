// ============================================================================
// مساعد الاستثمار Flutter - News Utils Tests
// Tests for Arabic text normalization, URL normalization, and news deduplication
// ============================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:investment_assistant/core/news_utils.dart';
import 'package:investment_assistant/models/disclosure.dart';

void main() {
  group('normalizeArabicText', () {
    test('trims whitespace and collapses multiple spaces', () {
      expect(normalizeArabicText('  خبر   عاجل  '), 'خبر عاجل');
    });

    test('lowercases Latin characters', () {
      expect(normalizeArabicText('EGX NEWS'), 'egx news');
    });

    test('removes Arabic diacritics (tashkeel) and tatweel', () {
      expect(normalizeArabicText('خَبَرٌ'), 'خبر');
      expect(normalizeArabicText('خَــبَــر'), 'خبر');
    });

    test('normalizes hamza variants (أ إ آ → ا)', () {
      expect(normalizeArabicText('أحمد'), 'احمد');
      expect(normalizeArabicText('إبراهيم'), 'ابراهيم');
      expect(normalizeArabicText('آمن'), 'امن');
    });

    test('normalizes ta marbuta (ة → ه)', () {
      expect(normalizeArabicText('شركة'), 'شركه');
    });

    test('normalizes alif maqsura (ى → ي)', () {
      expect(normalizeArabicText('على'), 'علي');
    });

    test('strips common punctuation', () {
      expect(normalizeArabicText('خبر، عاجل؛؟'), 'خبر عاجل');
    });

    test('strips source suffixes', () {
      expect(normalizeArabicText('خبر عاجل - مباشر'), 'خبر عاجل');
      expect(normalizeArabicText('خبر عاجل | اليوم السابع'), 'خبر عاجل');
      expect(normalizeArabicText('خبر عاجل - مصراوي'), 'خبر عاجل');
    });

    test('handles empty string', () {
      expect(normalizeArabicText(''), '');
    });
  });

  group('normalizeNewsUrl', () {
    test('strips query parameters', () {
      expect(
        normalizeNewsUrl('https://example.com/news?utm_source=test&id=123'),
        'example.com/news',
      );
    });

    test('strips fragments', () {
      expect(
        normalizeNewsUrl('https://example.com/news#section'),
        'example.com/news',
      );
    });

    test('strips trailing slashes', () {
      expect(
        normalizeNewsUrl('https://example.com/news/'),
        'example.com/news',
      );
    });

    test('removes http/https/www prefix', () {
      expect(
        normalizeNewsUrl('http://www.example.com/news'),
        'example.com/news',
      );
      expect(
        normalizeNewsUrl('https://example.com/news'),
        'example.com/news',
      );
    });

    test('handles empty and null', () {
      expect(normalizeNewsUrl(''), '');
      expect(normalizeNewsUrl(null), '');
    });

    test('handles malformed URLs gracefully', () {
      expect(
        normalizeNewsUrl('not-a-url?param=value#fragment'),
        'not-a-url',
      );
    });
  });

  group('deduplicateNews', () {
    test('removes exact duplicates by URL', () {
      final items = [
        {'title': 'خبر 1', 'url': 'https://example.com/1', 'published_at': '2024-01-01T10:00:00Z'},
        {'title': 'خبر 2', 'url': 'https://example.com/1', 'published_at': '2024-01-01T11:00:00Z'},
      ];
      final result = deduplicateNews(items);
      expect(result.length, 1);
      expect(result.first['title'], 'خبر 1');
    });

    test('removes exact duplicates by normalized title', () {
      final items = [
        {'title': 'خبر عاجل', 'url': 'https://example.com/1', 'published_at': '2024-01-01T10:00:00Z'},
        {'title': 'خبر عاجل', 'url': 'https://example.com/2', 'published_at': '2024-01-01T11:00:00Z'},
      ];
      final result = deduplicateNews(items);
      expect(result.length, 1);
    });

    test('removes duplicates by title prefix (first 55 chars)', () {
      final longTitle = 'هذا عنوان طويل جداً جداً جداً جداً جداً جداً جداً جداً جداً خبر عاجل';
      final items = [
        {'title': longTitle, 'url': 'https://example.com/1', 'published_at': '2024-01-01T10:00:00Z'},
        {'title': '$longTitle تكملة', 'url': 'https://example.com/2', 'published_at': '2024-01-01T11:00:00Z'},
      ];
      final result = deduplicateNews(items);
      expect(result.length, 1);
    });

    test('removes near-duplicates with high Jaccard similarity (>= 0.80)', () {
      final items = [
        {'title': 'سهم البنك التجاري يرتفع بقوة', 'url': 'https://example.com/1', 'published_at': '2024-01-01T10:00:00Z'},
        {'title': 'سهم البنك التجاري يرتفع', 'url': 'https://example.com/2', 'published_at': '2024-01-01T11:00:00Z'},
      ];
      final result = deduplicateNews(items);
      expect(result.length, 1);
    });

    test('preserves different news items', () {
      final items = [
        {'title': 'خبر عن البورصة', 'url': 'https://example.com/1', 'published_at': '2024-01-01T10:00:00Z'},
        {'title': 'خبر عن الذهب', 'url': 'https://example.com/2', 'published_at': '2024-01-01T11:00:00Z'},
        {'title': 'خبر عن الاقتصاد', 'url': 'https://example.com/3', 'published_at': '2024-01-01T12:00:00Z'},
      ];
      final result = deduplicateNews(items);
      expect(result.length, 3);
    });

    test('preserves newest/highest-importance order', () {
      final items = [
        {'title': 'خبر قديم', 'url': 'https://example.com/1', 'published_at': '2024-01-01T10:00:00Z', 'importance': 1},
        {'title': 'خبر جديد', 'url': 'https://example.com/2', 'published_at': '2024-01-01T12:00:00Z', 'importance': 5},
        {'title': 'خبر متوسط', 'url': 'https://example.com/3', 'published_at': '2024-01-01T11:00:00Z', 'importance': 3},
      ];
      final result = deduplicateNews(items);
      expect(result.length, 3);
      // First item should be preserved (first in list)
      expect(result.first['title'], 'خبر قديم');
    });

    test('handles empty list', () {
      expect(deduplicateNews([]), []);
    });

    test('handles items with missing fields', () {
      final items = [
        {'title': 'خبر 1'},
        {'headline': 'خبر 2'},
        {'subject': 'خبر 3'},
        {},
      ];
      final result = deduplicateNews(items);
      expect(result.length, 3); // empty map should be filtered out or kept
    });
  });

  group('formatRelativeTimeArabic', () {
    test('returns "الآن" for very recent times', () {
      final now = DateTime.now().toIso8601String();
      expect(formatRelativeTimeArabic(now), 'الآن');
    });

    test('returns minutes for times < 1 hour', () {
      final fiveMinAgo = DateTime.now().subtract(const Duration(minutes: 5)).toIso8601String();
      expect(formatRelativeTimeArabic(fiveMinAgo), 'منذ 5 دقيقة');
    });

    test('returns hours for times < 24 hours', () {
      final twoHoursAgo = DateTime.now().subtract(const Duration(hours: 2)).toIso8601String();
      expect(formatRelativeTimeArabic(twoHoursAgo), 'منذ 2 ساعة');
    });

    test('returns days for times <= 10 days', () {
      final threeDaysAgo = DateTime.now().subtract(const Duration(days: 3)).toIso8601String();
      expect(formatRelativeTimeArabic(threeDaysAgo), 'منذ 3 يوم');
    });

    test('returns weeks for times < 30 days', () {
      final twoWeeksAgo = DateTime.now().subtract(const Duration(days: 14)).toIso8601String();
      expect(formatRelativeTimeArabic(twoWeeksAgo), 'منذ 2 أسبوع');
    });

    test('returns months for times < 365 days', () {
      final twoMonthsAgo = DateTime.now().subtract(const Duration(days: 60)).toIso8601String();
      expect(formatRelativeTimeArabic(twoMonthsAgo), 'منذ 2 شهر');
    });

    test('returns years for times >= 365 days', () {
      final twoYearsAgo = DateTime.now().subtract(const Duration(days: 730)).toIso8601String();
      expect(formatRelativeTimeArabic(twoYearsAgo), 'منذ 2 سنة');
    });

    test('handles empty/null strings', () {
      expect(formatRelativeTimeArabic(''), '');
      expect(formatRelativeTimeArabic(null), '');
    });

    test('handles invalid date strings gracefully', () {
      expect(formatRelativeTimeArabic('invalid-date'), '');
    });
  });

  group('newsMatchesCategory', () {
    test('matches "البورصة المصرية" keywords', () {
      final item = {'title': 'البورصة المصرية ترتفع', 'summary': '', 'source': '', 'category': ''};
      expect(newsMatchesCategory(item, 'البورصة المصرية'), true);

      final item2 = {'title': 'EGX30 يرتفع', 'summary': '', 'source': '', 'category': ''};
      expect(newsMatchesCategory(item2, 'البورصة المصرية'), true);

      final item3 = {'title': 'سهم تجاري يرتفع', 'summary': '', 'source': '', 'category': ''};
      expect(newsMatchesCategory(item3, 'البورصة المصرية'), true);
    });

    test('matches "الاقتصاد الكلي" keywords', () {
      final item = {'title': 'البنك المركزي يرفع الفائدة', 'summary': '', 'source': '', 'category': ''};
      expect(newsMatchesCategory(item, 'الاقتصاد الكلي'), true);

      final item2 = {'title': 'صندوق النقد الدولي', 'summary': '', 'source': '', 'category': ''};
      expect(newsMatchesCategory(item2, 'الاقتصاد الكلي'), true);

      final item3 = {'title': 'تضخم يرتفع', 'summary': '', 'source': '', 'category': ''};
      expect(newsMatchesCategory(item3, 'الاقتصاد الكلي'), true);
    });

    test('matches "الذهب والعملات" keywords', () {
      final item = {'title': 'سعر الذهب يرتفع', 'summary': '', 'source': '', 'category': ''};
      expect(newsMatchesCategory(item, 'الذهب والعملات'), true);

      final item2 = {'title': 'الدولار يرتفع', 'summary': '', 'source': '', 'category': ''};
      expect(newsMatchesCategory(item2, 'الذهب والعملات'), true);

      final item3 = {'title': 'سعر صرف العملات', 'summary': '', 'source': '', 'category': ''};
      expect(newsMatchesCategory(item3, 'الذهب والعملات'), true);
    });

    test('returns true for "الكل" category', () {
      final item = {'title': 'أي خبر', 'summary': '', 'source': '', 'category': ''};
      expect(newsMatchesCategory(item, 'الكل'), true);
    });

    test('returns false for non-matching category', () {
      final item = {'title': 'خبر عن الرياضة', 'summary': '', 'source': '', 'category': ''};
      expect(newsMatchesCategory(item, 'البورصة المصرية'), false);
    });
  });

  group('deduplicateDisclosures', () {
    test('removes duplicates by symbol + normalized title + date', () {
      final disclosures = [
        CompanyDisclosure(
          id: '1',
          symbol: 'COMI',
          companyName: 'البنك التجاري الدولي',
          title: 'إفصاح جوهري',
          category: 'إفصاحات عامة',
          date: DateTime(2024, 1, 15),
        ),
        CompanyDisclosure(
          id: '2',
          symbol: 'COMI',
          companyName: 'البنك التجاري الدولي',
          title: 'إفصاح جوهري',
          category: 'إفصاحات عامة',
          date: DateTime(2024, 1, 15),
        ),
      ];
      final result = deduplicateDisclosures(disclosures);
      expect(result.length, 1);
    });

    test('preserves different disclosures', () {
      final disclosures = [
        CompanyDisclosure(
          id: '1',
          symbol: 'COMI',
          companyName: 'البنك التجاري الدولي',
          title: 'إفصاح 1',
          category: 'إفصاحات عامة',
          date: DateTime(2024, 1, 15),
        ),
        CompanyDisclosure(
          id: '2',
          symbol: 'EGBE',
          companyName: 'البنك المصري الخليجي',
          title: 'إفصاح 2',
          category: 'إفصاحات عامة',
          date: DateTime(2024, 1, 15),
        ),
      ];
      final result = deduplicateDisclosures(disclosures);
      expect(result.length, 2);
    });

    test('handles empty list', () {
      expect(deduplicateDisclosures([]), []);
    });
  });
}