import 'package:http/http.dart' as http;

http.Client createPlatformHttpClient({required Duration connectionTimeout}) {
  return http.Client();
}

bool isPlatformSocketException(Object error) {
  return false;
}
