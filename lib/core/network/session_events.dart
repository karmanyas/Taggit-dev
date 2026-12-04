import 'dart:async';

/// Decoupled channel for session-level events raised by the network layer.
///
/// The HTTP client cannot depend on the auth controller (that would create a
/// dependency cycle: auth -> repository -> http -> auth). Instead the client
/// emits here and the auth controller listens.
class SessionEvents {
  final _expired = StreamController<void>.broadcast();

  /// Fires when the server rejects our credentials (HTTP 401).
  Stream<void> get onSessionExpired => _expired.stream;

  void notifySessionExpired() {
    if (!_expired.isClosed) _expired.add(null);
  }

  Future<void> dispose() => _expired.close();
}
