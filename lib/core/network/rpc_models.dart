/// Error category raised by [KomariClient] for clean UI handling.
enum KomariErrorKind {
  network,
  unauthorized,
  privateSite,
  twoFactorRequired,
  twoFactorInvalid,
  methodNotFound,
  rpcError,
  serverError,
  invalidResponse,
}

class KomariException implements Exception {
  const KomariException({
    required this.kind,
    required this.message,
    this.code,
    this.httpStatus,
  });

  final KomariErrorKind kind;
  final String message;
  final int? code;
  final int? httpStatus;

  bool get needs2FA =>
      kind == KomariErrorKind.twoFactorRequired ||
      kind == KomariErrorKind.twoFactorInvalid;

  bool get isAuthFailure =>
      kind == KomariErrorKind.unauthorized ||
      kind == KomariErrorKind.privateSite;

  static KomariException fromMessage(
    String message, {
    int? code,
    int? httpStatus,
  }) {
    final lower = message.toLowerCase();
    if (lower.contains('invalid 2fa')) {
      return KomariException(
        kind: KomariErrorKind.twoFactorInvalid,
        message: '2FA 验证码错误，请重试',
        code: code,
        httpStatus: httpStatus,
      );
    }
    if (lower.contains('2fa code is required') ||
        (lower.contains('2fa') && lower.contains('required'))) {
      return KomariException(
        kind: KomariErrorKind.twoFactorRequired,
        message: '此操作需要 2FA 双重验证码',
        code: code,
        httpStatus: httpStatus,
      );
    }
    if (lower.contains('private site')) {
      return KomariException(
        kind: KomariErrorKind.privateSite,
        message: '该站点为私有站点，请先登录',
        code: code,
        httpStatus: httpStatus,
      );
    }
    if (code == -32601 || lower.contains('method not found')) {
      return KomariException(
        kind: KomariErrorKind.methodNotFound,
        message: message,
        code: code,
        httpStatus: httpStatus,
      );
    }
    if (httpStatus == 401 ||
        httpStatus == 403 ||
        lower.contains('unauthorized') ||
        lower.contains('permission denied') ||
        lower.contains('invalid credentials')) {
      return KomariException(
        kind: KomariErrorKind.unauthorized,
        message: lower.contains('invalid credentials')
            ? '用户名或密码错误'
            : (message.isNotEmpty ? message : '未授权或登录已过期'),
        code: code,
        httpStatus: httpStatus,
      );
    }
    return KomariException(
      kind: code != null ? KomariErrorKind.rpcError : KomariErrorKind.serverError,
      message: message.isNotEmpty ? message : '请求失败',
      code: code,
      httpStatus: httpStatus,
    );
  }

  @override
  String toString() => 'KomariException($kind, code=$code, status=$httpStatus): $message';
}

/// JSON-RPC 2.0 single request payload.
class JsonRpcRequest {
  const JsonRpcRequest({
    required this.id,
    required this.method,
    this.params,
  });

  final int id;
  final String method;
  final dynamic params;

  Map<String, dynamic> toJson() => {
    'jsonrpc': '2.0',
    'id': id,
    'method': method,
    if (params != null) 'params': params,
  };
}

/// Parsed JSON-RPC 2.0 response envelope.
class JsonRpcResponse {
  const JsonRpcResponse({
    required this.id,
    this.result,
    this.errorCode,
    this.errorMessage,
    this.errorData,
  });

  final dynamic id;
  final dynamic result;
  final int? errorCode;
  final String? errorMessage;
  final dynamic errorData;

  bool get hasError => errorCode != null || errorMessage != null;

  factory JsonRpcResponse.fromJson(Map<String, dynamic> json) {
    final err = json['error'];
    if (err is Map) {
      return JsonRpcResponse(
        id: json['id'],
        errorCode: err['code'] is num ? (err['code'] as num).toInt() : -32000,
        errorMessage: (err['message'] ?? 'RPC error').toString(),
        errorData: err['data'],
      );
    }
    return JsonRpcResponse(id: json['id'], result: json['result']);
  }
}
