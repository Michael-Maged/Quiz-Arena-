import 'package:dio/dio.dart';

import '../../../core/contracts/models/enums.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/interceptors/error_mapping_interceptor.dart';
import '../models/category_dto.dart';
import '../models/question_dto.dart';

/// Talks to the Open Trivia Database: the only class that calls `dio.get(...)`.
/// Owner: Part 2.
///
/// It gives back DTOs. The repository (step 11) turns them into the shared
/// models and saves them in the cache.
///
/// Every failure comes out as one of our [ApiException]s, never as a
/// `DioException`, so the layers above only need `on ApiException`.
class OpenTdbApi {
  /// [dio] is `DioClient.dio`: base URL, token, retry and error mapping are
  /// already set up there.
  OpenTdbApi({required this._dio});

  final Dio _dio;

  /// The API gives at most 50 questions per request (and our slider stops at 50).
  static const maxAmount = 50;

  /// `GET /api_category.php`: every category.
  Future<List<CategoryDto>> fetchCategories() =>
      _get('/api_category.php', CategoryDto.listFromJson);

  /// `GET /api.php?amount=10&category=9&difficulty=easy&type=multiple&encode=base64`.
  ///
  /// [categoryId] and [difficulty] `null` mean "any", so they are left out of the
  /// URL. The token is added by the token interceptor.
  Future<List<QuestionDto>> fetchQuestions({
    required int amount,
    int? categoryId,
    Difficulty? difficulty,
  }) async {
    final questions = await _get(
      '/api.php',
      QuestionDto.listFromJson,
      query: {
        'amount': amount.clamp(1, maxAmount),
        'category': ?categoryId,
        'difficulty': ?difficulty?.name,
        'type': 'multiple', // our game always has 4 answers
        'encode': 'base64', // no HTML codes like &quot; (see QuestionDto)
      },
    );
    // We asked for 'multiple', but we never trust the server blindly.
    return [
      for (final question in questions)
        if (question.isMultipleChoice) question,
    ];
  }

  /// Sends the GET request, checks the answer and reads it with [parse].
  Future<T> _get<T>(
    String path,
    T Function(Map<String, Object?> json) parse, {
    Map<String, Object?>? query,
  }) async {
    try {
      final response = await _dio.get<Object?>(path, queryParameters: query);
      final data = response.data;
      if (data is! Map<String, Object?>) {
        throw const FormatException('The answer is not a JSON object.');
      }
      // Normally the error-mapping interceptor already did this. Checking again
      // keeps this class correct even with a plain Dio (for example in tests).
      final problem = ErrorMappingInterceptor.fromResponseCode(data);
      if (problem != null) throw problem;
      return parse(data);
    } on DioException catch (e) {
      // No internet, timeout, 429, 5xx, bad response_code... → our exception.
      throw e.apiException;
    } on FormatException catch (e) {
      // Text that isn't base64 / UTF-8, or an answer that isn't JSON.
      throw ServerException(cause: e);
    } on TypeError catch (e) {
      // A field is missing or has the wrong type, e.g. "results" isn't a list.
      throw ServerException(cause: e);
    }
  }
}
