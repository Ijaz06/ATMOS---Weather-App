import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

http.Client createPlatformHttpClient({required Duration connectionTimeout}) {
  final ioClient = HttpClient()..connectionTimeout = connectionTimeout;
  return IOClient(ioClient);
}

bool isPlatformSocketException(Object error) {
  return error is SocketException;
}
