/// An API failure suitable for display, optionally linked to a school needing reconnection.
class ApiException implements Exception {
  /// Creates a failure with its HTTP [status] and displayable [message].
  const ApiException({required this.status, required this.message, this.reconnectPortal, this.accountDeleted = false});

  /// Teacher portal whose device credentials need to be renewed.
  final String? reconnectPortal;

  /// The instance explicitly revoked this notebook after its owner erased it.
  final bool accountDeleted;

  /// HTTP status returned by the instance.
  final int status;

  /// Localized explanation available to the interface.
  final String message;
  @override
  String toString() => message;
}
