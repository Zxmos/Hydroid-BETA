/// Exhaustive result type for API and repository calls.
sealed class ApiResult<T> {
  const ApiResult();

  bool get isSuccess => this is ApiSuccess<T>;
}

final class ApiSuccess<T> extends ApiResult<T> {
  const ApiSuccess(this.data);

  final T data;
}

final class ApiFailure<T> extends ApiResult<T> {
  const ApiFailure({
    required this.message,
    this.statusCode,
    this.isUnauthorized = false,
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;
  final bool isUnauthorized;
  final bool isNetworkError;
}
