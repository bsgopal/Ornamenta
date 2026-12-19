import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/saved_address.dart';
import '../net/authed_client.dart';
import '../../services/api_constants.dart';

class CustomerAddressService {
  CustomerAddressService({http.Client? client})
    : _client = client ?? AuthedClient();

  final http.Client _client;

  static final StreamController<Map<String, dynamic>> _realtimeEvents =
      StreamController<Map<String, dynamic>>.broadcast(sync: true);

  static Stream<Map<String, dynamic>> get realtimeEvents =>
      _realtimeEvents.stream;

  static void publishRealtimeEvent(Map<String, dynamic> event) {
    _realtimeEvents.add(event);
  }

  Future<List<SavedAddress>> list() async {
    final response = await _client
        .get(Uri.parse('${ApiConstants.baseUrl}/api/v1/me/addresses'))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError(_responseMessage(response));
    }
    final body = jsonDecode(response.body);
    if (body is! List) {
      throw const FormatException(
        'The address service returned an invalid response.',
      );
    }
    return [
      for (final item in body)
        if (item is Map) SavedAddress.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  Future<SavedAddress> save(SavedAddress address) async {
    final isUpdate = address.id.isNotEmpty;
    final uri = Uri.parse('${ApiConstants.baseUrl}/api/v1/me/addresses');
    final headers = const {'Content-Type': 'application/json'};
    final requestBody = jsonEncode(address.toJson());
    final response =
        await (isUpdate
                ? _client.put(uri, headers: headers, body: requestBody)
                : _client.post(uri, headers: headers, body: requestBody))
            .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError(_responseMessage(response));
    }
    final body = jsonDecode(response.body);
    if (body is! Map) {
      throw const FormatException(
        'The address service returned an invalid response.',
      );
    }
    return SavedAddress.fromJson(Map<String, dynamic>.from(body));
  }

  Future<void> remove(String id) async {
    final response = await _client
        .delete(Uri.parse('${ApiConstants.baseUrl}/api/v1/me/addresses/$id'))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 204) {
      throw StateError(_responseMessage(response));
    }
  }

  String _responseMessage(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      if (body is Map) {
        return (body['detail'] ??
                body['title'] ??
                body['message'] ??
                'Address request failed (${response.statusCode}).')
            .toString();
      }
    } on FormatException {
      // The server may return a non-JSON error body.
    }
    return 'Address request failed (${response.statusCode}).';
  }
}
