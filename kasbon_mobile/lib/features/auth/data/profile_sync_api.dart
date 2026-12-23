import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class ProfileSyncResult {
  const ProfileSyncResult._({required this.ok, this.message});
  final bool ok;
  final String? message;
  const ProfileSyncResult.success() : this._(ok: true);
  const ProfileSyncResult.failure(String message)
    : this._(ok: false, message: message);
}

class ProfileSyncApi {
  ProfileSyncApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? defaultBaseUrl;

  static const String defaultBaseUrl = 'https://proyek-kasbon.vercel.app';
  final http.Client _client;
  final String _baseUrl;

  Future<ProfileSyncResult> syncProfile({
    required String idToken,
    required String nama,
    String? nomorWa,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/profile');
    final body = <String, dynamic>{
      'nama': nama,
      if (nomorWa != null && nomorWa.isNotEmpty) 'nomor_wa': nomorWa,
    };
    try {
      final res = await _client
          .post(
            uri,
            headers: {
              'content-type': 'application/json',
              'authorization': 'Bearer $idToken',
            },
            body: jsonEncode(body),
          )
          .timeout(timeout);
      if (res.statusCode == 200) return const ProfileSyncResult.success();
      return ProfileSyncResult.failure(
        'Server menolak permintaan (${res.statusCode}).',
      );
    } on TimeoutException {
      return const ProfileSyncResult.failure('Permintaan ke server terlalu lama.');
    } catch (_) {
      return const ProfileSyncResult.failure('Tidak bisa terhubung ke server.');
    }
  }
}
