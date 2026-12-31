import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'http_client_factory.dart';

enum NetworkErrorType {
  timeout,
  offline,
  dns,
  server,
  client,
  malformedResponse,
  emptyResponse,
}

class AppNetworkException implements Exception {
  final NetworkErrorType type;
  final String message;
  final int? statusCode;

  const AppNetworkException({
    required this.type,
    required this.message,
    this.statusCode,
  });

  bool get isRetryable =>
      type == NetworkErrorType.timeout ||
      type == NetworkErrorType.offline ||
      type == NetworkErrorType.server ||
      type == NetworkErrorType.dns;

  @override
  String toString() => message;
}

class ApiClient {
  final Duration connectionTimeout;
  final Duration requestTimeout;
  final int maxRetries;
  final Duration retryBaseDelay;
  final http.Client _client;
  final bool _ownsClient;

  ApiClient({
    this.connectionTimeout = const Duration(seconds: 6),
    this.requestTimeout = const Duration(seconds: 10),
    this.maxRetries = 1,
    this.retryBaseDelay = const Duration(milliseconds: 450),
    http.Client? client,
  })  : _client = client ??
            createHttpClient(connectionTimeout: connectionTimeout),
        _ownsClient = client == null;

  /// Executes a GET request with configurable timeouts, safe exponential
  /// backoff retries, and typed error mapping.
  Future<Map<String, dynamic>> getJson(
    Uri uri, {
    Map<String, String>? headers,
    Duration? timeout,
    int? retries,
  }) async {
    final effectiveTimeout = timeout ?? requestTimeout;
    final effectiveRetries = retries ?? maxRetries;
    AppNetworkException? lastError;

    for (int attempt = 0; attempt <= effectiveRetries; attempt++) {
      try {
        final response = await _client
            .get(
              uri,
              headers: {
                'Accept': 'application/json',
                ...?headers,
              },
            )
            .timeout(effectiveTimeout);

        final statusCode = response.statusCode;
        if (statusCode >= 200 && statusCode < 300) {
          final body = utf8.decode(response.bodyBytes).trim();
          if (body.isEmpty) {
            throw const AppNetworkException(
              type: NetworkErrorType.emptyResponse,
              message: 'The server returned an empty response.',
            );
          }

          final dynamic decoded;
          try {
            decoded = jsonDecode(body);
          } on FormatException {
            throw const AppNetworkException(
              type: NetworkErrorType.malformedResponse,
              message: 'Invalid data received from the weather service.',
            );
          }

          if (decoded is! Map<String, dynamic>) {
            throw const AppNetworkException(
              type: NetworkErrorType.malformedResponse,
              message: 'Unexpected response format received from the server.',
            );
          }

          return decoded;
        }

        if (statusCode == 429 || statusCode >= 500) {
          lastError = AppNetworkException(
            type: NetworkErrorType.server,
            statusCode: statusCode,
            message: statusCode == 429
                ? 'Too many requests right now. Please try again shortly.'
                : 'Weather service is temporarily unavailable (HTTP $statusCode).',
          );
        } else {
          throw AppNetworkException(
            type: NetworkErrorType.client,
            statusCode: statusCode,
            message: 'Request could not be completed (HTTP $statusCode).',
          );
        }
      } on AppNetworkException catch (error) {
        if (!error.isRetryable || attempt >= effectiveRetries) {
          rethrow;
        }
        lastError = error;
      } on TimeoutException {
        lastError = const AppNetworkException(
          type: NetworkErrorType.timeout,
          message: 'Connection timed out. Check your network and try again.',
        );
      } on http.ClientException catch (error) {
        lastError = _classifyClientError(error);
      } catch (error) {
        if (isSocketException(error)) {
          lastError = _classifySocketError(error);
        } else {
          throw const AppNetworkException(
            type: NetworkErrorType.client,
            message: 'Unable to complete the network request.',
          );
        }
      }

      if (attempt < effectiveRetries) {
        final delay = retryBaseDelay * (1 << attempt);
        await Future<void>.delayed(delay);
      }
    }

    throw lastError ??
        const AppNetworkException(
          type: NetworkErrorType.offline,
          message: 'Unable to reach the server. Check your internet connection.',
        );
  }

  AppNetworkException _classifyClientError(http.ClientException error) {
    final lower = error.message.toLowerCase();
    if (lower.contains('failed host lookup') ||
        lower.contains('name resolution') ||
        lower.contains('no address associated')) {
      return const AppNetworkException(
        type: NetworkErrorType.dns,
        message: 'Could not reach the server. Check DNS or internet connection.',
      );
    }
    return const AppNetworkException(
      type: NetworkErrorType.offline,
      message: 'Network error. Please check your internet connection.',
    );
  }

  AppNetworkException _classifySocketError(Object error) {
    final lower = error.toString().toLowerCase();
    if (lower.contains('failed host lookup') ||
        lower.contains('no address associated') ||
        lower.contains('name or service not known')) {
      return const AppNetworkException(
        type: NetworkErrorType.dns,
        message: 'Could not resolve server address. Check your connection.',
      );
    }
    return const AppNetworkException(
      type: NetworkErrorType.offline,
      message: 'No internet connection. Showing saved data if available.',
    );
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
