import 'dart:convert';

import 'package:flutter/foundation.dart'
    show compute, kProfileMode, kReleaseMode;
import 'package:flutter/services.dart';

import '../models/phrase.dart';
import 'remote_controls.dart';

enum ThaiAudioForm { shared, male, female }

class ThaiAudioEntry {
  const ThaiAudioEntry({
    required this.phraseId,
    required this.form,
    required this.thai,
    required this.assetPath,
  });

  final String phraseId;
  final ThaiAudioForm form;
  final String thai;

  /// Relative to Flutter's default `assets/` directory.
  final String assetPath;
}

class ThaiAudioCatalog {
  ThaiAudioCatalog._(Map<(String, ThaiAudioForm), ThaiAudioEntry> entries)
    : _entries = Map.unmodifiable(entries);

  static const manifestAsset = 'assets/data/thai_audio_manifest.json';

  final Map<(String, ThaiAudioForm), ThaiAudioEntry> _entries;

  factory ThaiAudioCatalog.empty() => ThaiAudioCatalog._(const {});

  factory ThaiAudioCatalog.fromJson(Map<String, dynamic> json) {
    if (json['schemaVersion'] != 1) {
      throw const FormatException('Unsupported Thai audio manifest version.');
    }
    final rawEntries = json['entries'];
    if (rawEntries is! List) {
      throw const FormatException(
        'Thai audio manifest entries must be a list.',
      );
    }

    final entries = <(String, ThaiAudioForm), ThaiAudioEntry>{};
    for (final raw in rawEntries) {
      if (raw is! Map) {
        throw const FormatException(
          'Thai audio manifest entry must be an object.',
        );
      }
      final value = Map<String, dynamic>.from(raw);
      final phraseId = value['phraseId'];
      final rawForm = value['form'];
      final thai = value['thai'];
      final assetPath = value['asset'];
      if (phraseId is! String || phraseId.trim().isEmpty) {
        throw const FormatException('Thai audio phraseId must be non-empty.');
      }
      if (thai is! String || thai.trim().isEmpty) {
        throw const FormatException('Thai audio text must be non-empty.');
      }
      if (assetPath is! String || !_isSafeMp3Path(assetPath)) {
        throw const FormatException(
          'Thai audio asset must be a bundled MP3 path.',
        );
      }
      final form = ThaiAudioForm.values.where((item) => item.name == rawForm);
      if (form.isEmpty) {
        throw const FormatException(
          'Thai audio form must be shared, male, or female.',
        );
      }
      final entry = ThaiAudioEntry(
        phraseId: phraseId,
        form: form.single,
        thai: thai,
        assetPath: assetPath,
      );
      final key = (phraseId, entry.form);
      if (entries.containsKey(key)) {
        throw FormatException(
          'Duplicate Thai audio mapping for $phraseId/${entry.form.name}.',
        );
      }
      entries[key] = entry;
    }
    return ThaiAudioCatalog._(entries);
  }

  static Future<ThaiAudioCatalog> load(AssetBundle bundle) async {
    final files = await Future.wait([
      bundle.loadString(manifestAsset),
      bundle.loadString('assets/data/course_audio_manifest.json'),
      bundle
          .loadString('assets/data/alphabet_tones_audio_manifest.json')
          .catchError((_) => '{"schemaVersion":1,"entries":[]}'),
    ]);
    final merged = kReleaseMode || kProfileMode
        ? await compute(_decodeAudioManifests, (files[0], files[1], files[2]))
        : _decodeAudioManifests((files[0], files[1], files[2]));
    return ThaiAudioCatalog.fromJson(merged);
  }

  ThaiAudioEntry? match(Phrase phrase, String politeStyle) {
    final text = phrase.thaiFor(politeStyle);
    if (text.trim().isEmpty) return null;

    final selectedForm = switch (politeStyle) {
      'male' => ThaiAudioForm.male,
      'female' => ThaiAudioForm.female,
      _ => ThaiAudioForm.shared,
    };
    final remote = RemoteControls.instance.audio[(phrase.id, politeStyle)];
    if (remote != null &&
        RemoteControls.instance.line(phrase.id, politeStyle)['thai'] == text) {
      return ThaiAudioEntry(
        phraseId: phrase.id,
        form: selectedForm,
        thai: text,
        assetPath: remote,
      );
    }
    final source = phrase.audioSources[politeStyle] ?? phrase.id;
    final selected = _entries[(source, selectedForm)];
    if (selected != null && selected.thai == text) return selected;

    final shared = _entries[(source, ThaiAudioForm.shared)];
    if (shared != null && shared.thai == text) return shared;
    return null;
  }

  static bool _isSafeMp3Path(String path) {
    if (path.split('/').length != 3 ||
        !path.startsWith('audio/thai/') ||
        path.contains('\\') ||
        path.contains('//') ||
        path.split('/').any((part) => part == '.' || part == '..') ||
        !path.toLowerCase().endsWith('.mp3')) {
      return false;
    }
    return true;
  }
}

Map<String, dynamic> _decodeAudioManifests((String, String, String) raw) {
  final (contents, courseContents, alphabetContents) = raw;
  final decoded = jsonDecode(contents);
  if (decoded is! Map) {
    throw const FormatException('Thai audio manifest must be a JSON object.');
  }
  final base = Map<String, dynamic>.from(decoded);
  final course = jsonDecode(courseContents) as Map;
  final alphabet = jsonDecode(alphabetContents) as Map;
  return {
    'schemaVersion': 1,
    'entries': [
      ...base['entries'] as List,
      ...course['entries'] as List,
      ...alphabet['entries'] as List,
    ],
  };
}
