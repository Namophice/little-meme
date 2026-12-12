/// 统一的成功 / 失败模型。
///
/// 数据层与导入流水线使用它表达可预期失败（格式不支持、文件损坏等），
/// 不可恢复错误仍直接抛出并由上层兜底。
sealed class Result<T> {
  const Result();

  bool get isSuccess => this is Success<T>;

  bool get isFailure => this is Failure<T>;

  T? get valueOrNull => switch (this) {
    Success<T>(:final value) => value,
    Failure<T>() => null,
  };
}

final class Success<T> extends Result<T> {
  const Success(this.value);

  final T value;
}

final class Failure<T> extends Result<T> {
  const Failure(this.error);

  final AppError error;
}

/// 可展示给用户的错误。
class AppError implements Exception {
  const AppError(this.message, {this.cause, this.stackTrace});

  final String message;
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() => 'AppError: $message';
}
