import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'progress_doc.dart';

abstract interface class ProgressStore {
  Future<ProgressDoc> load();
  Future<void> save(ProgressDoc doc);
}

/// Keeps progress in memory only (tests, or as a fallback).
class InMemoryProgressStore implements ProgressStore {
  InMemoryProgressStore([ProgressDoc? initial]) : _json = initial?.toJson();

  Map<String, dynamic>? _json;

  @override
  Future<ProgressDoc> load() async {
    final j = _json;
    if (j == null) {
      final doc = ProgressDoc.empty();
      _json = doc.toJson();
      return doc;
    }
    return ProgressDoc.fromJson(j);
  }

  @override
  Future<void> save(ProgressDoc doc) async => _json = doc.toJson();
}

/// One JSON file in the app's documents folder, written atomically:
/// a temp file first, then a rename over the old file.
class JsonFileProgressStore implements ProgressStore {
  JsonFileProgressStore(this.file);
  final File file;

  @override
  Future<ProgressDoc> load() async {
    if (!await file.exists()) return ProgressDoc.empty(); // new install
    try {
      final json = jsonDecode(await file.readAsString());
      if (json is Map<String, dynamic>) return ProgressDoc.fromJson(json);
    } catch (e) {
      debugPrint('progress: unreadable file, starting fresh ($e)');
    }
    return ProgressDoc.empty();
  }

  @override
  Future<void> save(ProgressDoc doc) async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(doc.toJson()), flush: true);
    await tmp.rename(file.path);
  }
}
