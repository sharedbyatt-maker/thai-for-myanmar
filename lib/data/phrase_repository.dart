import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/phrase.dart';
import '../learning/course_catalog.dart';
import '../services/remote_controls.dart';

class PhraseRepository {
  PhraseRepository({
    required this.categories,
    required this.phrases,
    CourseCatalog? course,
  }) : _course = course;
  CourseCatalog? _course;
  CourseCatalog? get course => _course;
  void cacheCourse(CourseCatalog value) {
    if (_course != null) return;
    _course = value;
    _index = null;
  }

  List<_SearchRow>? _index;
  int _revision = -1;

  List<_SearchRow> get _rows {
    final revision = RemoteControls.instance.revision;
    if (_index == null || _revision != revision) {
      _revision = revision;
      _index = [
        for (final phrase in phrases) _SearchRow(phrase),
        for (final line in _course?.lines.values ?? const <CourseLine>[])
          _SearchRow(_coursePhrase(line)),
      ];
    }
    return _index!;
  }

  Iterable<Phrase> get searchablePhrases => _rows.map((row) => row.phrase);

  Phrase _coursePhrase(CourseLine line) {
    final male = line.thai('male');
    final female = line.thai('female');
    final readings = {line.romanized('male'), line.romanized('female')};
    return Phrase(
      id: line.id,
      categoryId: 'course',
      thai: male == female ? male : '$male / $female',
      thaiMale: male,
      thaiFemale: female,
      myanmar: {line.myFor('male'), line.myFor('female')}.join(' / '),
      pronunciation: readings.join(' / '),
      english: '',
      keywords: [line.my, ...readings],
      tags: const [],
      audioSources: {
        for (final style in ['male', 'female'])
          if (line.source(style).isNotEmpty) style: line.source(style),
      },
    );
  }

  final List<PhraseCategory> categories;
  final List<Phrase> phrases;

  static Future<PhraseRepository> load(AssetBundle bundle) async {
    final categoryJson =
        jsonDecode(
              await bundle.loadString('assets/data/phrase_categories.json'),
            )
            as List<dynamic>;
    final phraseJson =
        jsonDecode(await bundle.loadString('assets/data/phrases.json'))
            as List<dynamic>;
    CourseCatalog? course;
    try {
      course = await CourseCatalog.load(bundle);
    } catch (_) {
      // A damaged optional course must not block the existing phrase library.
    }
    return PhraseRepository(
      course: course,
      categories: categoryJson
          .map((row) => PhraseCategory.fromJson(row as Map<String, dynamic>))
          .toList(growable: false),
      phrases: phraseJson
          .map((row) => Phrase.fromJson(row as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  PhraseCategory? categoryFor(String id) {
    for (final category in categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  List<Phrase> inCategory(String categoryId) => phrases
      .where((phrase) => phrase.categoryId == categoryId)
      .toList(growable: false);

  List<Phrase> search(String query, {String? categoryId}) {
    final needle = normalize(query);
    if (needle.isEmpty) {
      return categoryId == null ? phrases.toList() : inCategory(categoryId);
    }
    final matches = <(int, Phrase)>[];
    for (final row in _rows) {
      final phrase = row.phrase;
      if (categoryId != null && phrase.categoryId != categoryId) continue;
      if (!row.text.contains(needle)) continue;
      matches.add((row.rank(needle), phrase));
    }
    matches.sort((a, b) {
      final byRank = a.$1.compareTo(b.$1);
      return byRank != 0 ? byRank : a.$2.id.compareTo(b.$2.id);
    });
    final seen = <(String, String)>{};
    final result = <Phrase>[];
    for (final (_, phrase) in matches) {
      final pair = (phrase.thaiFor('male'), phrase.thaiFor('female'));
      if (seen.add(pair)) result.add(phrase);
    }
    return result;
  }

  static final _spaces = RegExp(r'\s+');

  static String normalize(String input) => input
      .toLowerCase()
      .replaceAll('\u200b', '')
      .replaceAll('စျ', 'ဈ')
      .trim()
      .replaceAll(_spaces, ' ');
}

class _SearchRow {
  _SearchRow(this.phrase)
    : text = PhraseRepository.normalize(phrase.searchableText),
      terms = [
        phrase.thaiFor('male'),
        phrase.thaiFor('female'),
        phrase.myanmar.replaceFirst(RegExp(r'။$'), ''),
        phrase.english,
        ...phrase.keywords,
      ].map(PhraseRepository.normalize).toList();

  final Phrase phrase;
  final String text;
  final List<String> terms;

  int rank(String query) {
    final offset = phrase.categoryId == 'course' ? 1 : 0;
    if (terms.contains(query)) return offset;
    if (terms.any((term) => term.startsWith(query))) return 2 + offset;
    return 4 + offset;
  }
}
