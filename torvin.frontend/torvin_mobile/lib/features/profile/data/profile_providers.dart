import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:torvin_core/torvin_core.dart';

/// Verzija aplikacije iz paketa, za dno Profila.
final appVersionProvider = FutureProvider<String>(
  (ref) async => (await PackageInfo.fromPlatform()).version,
  retry: noRetry,
);

/// Moj profil (`ProfileResponse` na backendu).
class Profile {
  const Profile({
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.email,
    required this.phoneNumber,
    required this.photoUrl,
  });

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    firstName: json['firstName'] as String,
    lastName: json['lastName'] as String,
    username: json['username'] as String,
    email: json['email'] as String,
    phoneNumber: json['phoneNumber'] as String?,
    photoUrl: json['photoUrl'] as String?,
  );

  final String firstName;
  final String lastName;
  final String username;
  final String email;
  final String? phoneNumber;

  /// `null` kad nema slike; adresa se mijenja sa svakom novom slikom.
  final String? photoUrl;
}

/// Pozivi `/me/*`. Korisnika server uzima iz tokena.
class ProfileRepository {
  const ProfileRepository(this._api);

  final ApiClient _api;

  Future<Profile> get() async => Profile.fromJson((await _api.get('/me'))!);

  Future<Profile> update({required String firstName, required String lastName, required String? phoneNumber}) async =>
      Profile.fromJson(
        (await _api.put('/me', body: {'firstName': firstName, 'lastName': lastName, 'phoneNumber': phoneNumber}))!,
      );

  /// Vraća novu sesiju: server promjenom lozinke poništava stari token.
  Future<AuthSession> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async => AuthSession.fromJson(
    (await _api.put(
      '/me/password',
      body: {'currentPassword': currentPassword, 'newPassword': newPassword, 'confirmPassword': confirmPassword},
    ))!,
  );

  Future<Profile> setPhoto(UploadFile photo) async =>
      Profile.fromJson((await _api.putForm('/me/photo', fields: const {}, file: photo))!);

  Future<Profile> deletePhoto() async => Profile.fromJson((await _api.delete('/me/photo'))!);
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) => ProfileRepository(ref.watch(apiClientProvider)));

final profileProvider = FutureProvider.autoDispose<Profile>(
  (ref) => ref.read(profileRepositoryProvider).get(),
  retry: noRetry,
);

/// Izbor slike s kamere ili iz galerije. Slika se smanjuje na uređaju, da stane u serversku granicu.
class ProfilePhotoPicker {
  const ProfilePhotoPicker();

  static const double _maxSide = 1024;
  static const int _quality = 85;

  /// `null` kad korisnik odustane.
  Future<Uint8List?> pick(ImageSource source) async {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: _maxSide,
      maxHeight: _maxSide,
      imageQuality: _quality,
    );
    return file?.readAsBytes();
  }
}

/// Iza providera, jer u testu nema kamere ni galerije.
final profilePhotoPickerProvider = Provider<ProfilePhotoPicker>((ref) => const ProfilePhotoPicker());

/// Fajl za slanje, s tipom prema sadržaju (server ga ionako provjerava po prvim bajtovima). `null` za ostale formate.
UploadFile? photoUpload(Uint8List bytes) {
  bool starts(List<int> signature, [int offset = 0]) =>
      bytes.length >= offset + signature.length &&
      Iterable<int>.generate(signature.length).every((i) => bytes[offset + i] == signature[i]);

  final (type, extension) = starts([0xFF, 0xD8, 0xFF])
      ? ('image/jpeg', 'jpg')
      : starts([0x89, 0x50, 0x4E, 0x47])
      ? ('image/png', 'png')
      : starts([0x52, 0x49, 0x46, 0x46]) && starts([0x57, 0x45, 0x42, 0x50], 8)
      ? ('image/webp', 'webp')
      : (null, null);
  return type == null
      ? null
      : UploadFile(field: 'image', bytes: bytes, fileName: 'slika.$extension', contentType: type);
}
