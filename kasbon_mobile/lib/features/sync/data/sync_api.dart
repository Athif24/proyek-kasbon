import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'sync_models.dart';

abstract class SyncApi {
  Future<PushResponse> push({
    required String idToken,
    required List<SyncDebt> debts,
    required List<SyncPayment> payments,
  });

  Future<PullResponse> pull({
    required String idToken,
    String? cursor,
    int limit = syncPullPageLimit,
  });
}

class HttpSyncApi implements SyncApi {
  HttpSyncApi({http.Client? client, String? baseUrl, this.timeout = const Duration(seconds: 15)})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? 'https://proyek-kasbon.vercel.app';

  final http.Client _client;
  final String _baseUrl;
  final Duration timeout;

  Map<String, String> _headers(String idToken) => {
        'content-type': 'application/json',
        'authorization': 'Bearer $idToken',
      };

  Map<String, dynamic> _decode(http.Response res) {
    if (res.statusCode == 403) {
      try {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        if (body['code'] == 'BELUM_ADA_PROFIL') {
          throw SyncProfileMissingException();
        }
      } catch (e) {
        if (e is SyncProfileMissingException) rethrow;
      }
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      String? code;
      try {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        code = body['code'] as String?;
      } catch (_) {}
      throw SyncHttpException(
        res.statusCode,
        code,
        'Server menolak permintaan (${res.statusCode}).',
      );
    }
    try {
      return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw const SyncTransportException('Respons server tidak valid.');
    }
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(timeout);
    } on TimeoutException {
      throw const SyncTransportException('Permintaan ke server terlalu lama.');
    } on SyncProfileMissingException {
      rethrow;
    } on SyncHttpException {
      rethrow;
    } on SyncTransportException {
      rethrow;
    } catch (_) {
      throw const SyncTransportException('Tidak bisa terhubung ke server.');
    }
  }

  @override
  Future<PushResponse> push({
    required String idToken,
    required List<SyncDebt> debts,
    required List<SyncPayment> payments,
  }) async {
    final res = await _send(
      () => _client.post(
        Uri.parse('$_baseUrl/sync/push'),
        headers: _headers(idToken),
        body: jsonEncode({
          'debts': [for (final d in debts) d.toJson()],
          'payments': [for (final p in payments) p.toJson()],
        }),
      ),
    );
    return PushResponse.fromJson(_decode(res));
  }

  @override
  Future<PullResponse> pull({
    required String idToken,
    String? cursor,
    int limit = syncPullPageLimit,
  }) async {
    final query = <String, String>{'limit': '$limit'};
    if (cursor != null && cursor.isNotEmpty) query['cursor'] = cursor;
    final res = await _send(
      () => _client.get(
        Uri.parse('$_baseUrl/sync/pull').replace(queryParameters: query),
        headers: _headers(idToken),
      ),
    );
    return PullResponse.fromJson(_decode(res));
  }
}
