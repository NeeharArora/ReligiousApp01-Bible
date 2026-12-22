import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../data/bible.dart';

/// Where downloadable Bibles are hosted, for example `https://example.com/bibles`.
/// Set with `--dart-define=BIBLE_HOST=...`. Empty until a host is chosen.
/// Once it is set, the privacy policy must say that the host sees the person's
/// internet address.
const bibleHost = String.fromEnvironment('BIBLE_HOST');

class DownloadException implements Exception {
  const DownloadException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Loads built-in Bibles from the app and keeps downloaded ones on the phone.
class BibleStore {
  BibleStore({
    required this.bundle,
    required this.directory,
    http.Client? client,
    this.host = bibleHost,
  }) : _client = client ?? http.Client();

  final AssetBundle bundle;
  final Directory directory;
  final String host;
  final http.Client _client;

  bool get canDownload => host.isNotEmpty;

  File _file(String id) => File('${directory.path}/$id.json');

  bool isInstalled(BibleInfo info) =>
      info.isBuiltIn || _file(info.id).existsSync();

  Future<Bible> load(String id) async {
    final info = bibleInfo(id);
    final source = info.isBuiltIn
        ? await bundle.loadString('assets/bibles/$id.json', cache: false)
        : await _file(id).readAsString();
    return compute(Bible.parse, source);
  }

  Future<void> download(
    BibleInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    if (!canDownload) {
      throw const DownloadException('Downloads are not available yet.');
    }
    final bytes = BytesBuilder(copy: false);
    try {
      final response = await _client.send(
        http.Request('GET', Uri.parse('$host/${info.id}.json')),
      );
      if (response.statusCode != 200) {
        throw const DownloadException(
          'This Bible could not be downloaded. Please try again later.',
        );
      }
      await for (final chunk in response.stream) {
        bytes.add(chunk);
        onProgress?.call((bytes.length / info.downloadBytes!).clamp(0, 1));
      }
    } on http.ClientException {
      throw const DownloadException(
        'The download stopped. Check your connection and try again.',
      );
    } on SocketException {
      throw const DownloadException(
        'The download stopped. Check your connection and try again.',
      );
    }
    final data = bytes.takeBytes();
    if (sha256.convert(data).toString() != info.downloadSha256) {
      throw const DownloadException(
        'The downloaded file was damaged. Please try again.',
      );
    }
    await directory.create(recursive: true);
    // Write beside the final name first, so a crash never leaves half a Bible.
    final partial = File('${_file(info.id).path}.part');
    await partial.writeAsBytes(data, flush: true);
    await partial.rename(_file(info.id).path);
  }

  Future<void> remove(BibleInfo info) async {
    assert(!info.isBuiltIn);
    final file = _file(info.id);
    if (file.existsSync()) await file.delete();
  }
}
