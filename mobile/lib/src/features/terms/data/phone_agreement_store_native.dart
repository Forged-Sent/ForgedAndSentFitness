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

  @override
  Future<void> save(PhoneAgreement agreement) async {
    await folder.create(recursive: true);
    final next = File('${file.path}.next');
    await next.writeAsString(jsonEncode(agreement.toJson()), flush: true);
    await next.rename(file.path);
  }
}
