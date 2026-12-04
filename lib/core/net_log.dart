import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Debug-only console logging for check-in and location traffic.
///
/// Output looks like:
///   [NET][app] -> POST http://.../staff/location  body={latitude: .., longitude: ..}
///   [NET][app] <- 200 POST http://.../staff/location  data={ok: true, throttled: false}
///   [NET][bg]  x  500 POST ...  reply=...
///
/// The Authorization header is never printed.
///
/// Release builds print nothing unless they are built with
/// `--dart-define=NET_LOG=true` (for test phones only: the lines include
/// latitude and longitude).
const bool _netLogEnabled = bool.fromEnvironment('NET_LOG');

void logNet(String tag, String message) {
  if (kDebugMode || _netLogEnabled) debugPrint('[NET][$tag] $message');
}

class NetLogInterceptor extends Interceptor {
  NetLogInterceptor(this.tag);

  /// 'app' for the foreground ApiClient, 'bg' for the location background isolate.
  final String tag;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    logNet(tag, '-> ${options.method} ${options.uri}  body=${options.data}');
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final o = response.requestOptions;
    logNet(
      tag,
      '<- ${response.statusCode} ${o.method} ${o.uri}  data=${response.data}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final o = err.requestOptions;
    final status = err.response?.statusCode ?? err.type.name;
    logNet(
      tag,
      'x $status ${o.method} ${o.uri}  reply=${err.response?.data ?? err.message}',
    );
    handler.next(err);
  }
}
