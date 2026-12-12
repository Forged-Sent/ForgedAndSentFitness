import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/terms.dart';
import 'phone_agreement_store.dart';

/// On a phone: the app's own file, in its support folder.
Future<PhoneAgreementStore> openPhoneAgreementStore() async =>
    FilePhoneAgreementStore(await getApplicationSupportDirectory());

/// The agreement kept in `terms_agreement.json` in [folder], beside the
/// database files and apart from them.
///
/// A save writes a new file beside it, flushes it to disk, then renames it
/// over the old one, so a phone that dies in the middle keeps either the
/// old agreement or the new one, never half of one.
class FilePhoneAgreementStore implements PhoneAgreementStore {
  FilePhoneAgreementStore(this.folder);

  final Directory folder;

  static const String fileName = 'terms_agreement.json';

  File get file => File('${folder.path}${Platform.pathSeparator}$fileName');

  @override
  Future<PhoneAgreement?> read() async {
    try {
      if (!await file.exists()) return null;
      return PhoneAgreement.fromJson(jsonDecode(await file.readAsString()));
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  /// The save before this one, which the next save waits for: saves are
  /// made one after the other, in the order they were asked for.
  Future<void> _last = Future<void>.value();
  int _saves = 0;

  @override
  Future<void> save(PhoneAgreement agreement) {
    final previous = _last;
    final saving = () async {
      try {
        await previous;
      } catch (_) {
        // An earlier save that failed told its own caller.
      }
      await folder.create(recursive: true);
      // A file of its own for each save, renamed over the old one only once
      // it is wholly written.
      final next = File('${file.path}.${pid}_${++_saves}.next');
      try {
        await next.writeAsString(jsonEncode(agreement.toJson()), flush: true);
        await next.rename(file.path);
      } catch (_) {
        try {
          if (await next.exists()) await next.delete();
        } catch (_) {
          // Left behind; it is never read.
        }
        rethrow;
      }
    }();
    _last = saving;
    return saving;
  }
}
