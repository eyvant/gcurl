import '../models/request_spec.dart';
import 'transport_stub.dart'
    if (dart.library.io) 'transport_io.dart'
    if (dart.library.js_interop) 'transport_web.dart' as impl;

/// Sends a [RequestSpec] and produces a [ResponseResult] with a curl -v style log.
abstract class Transport {
  factory Transport() => impl.createTransport();

  /// Whether options like "insecure" and redirect control are honoured.
  bool get supportsLowLevelOptions;

  Future<ResponseResult> send(RequestSpec spec);

  /// Aborts the in-flight request, if any.
  void cancel();
}

const userAgent = 'gcurl/1.0';

class CancelledException implements Exception {
  @override
  String toString() => 'Request cancelled';
}
