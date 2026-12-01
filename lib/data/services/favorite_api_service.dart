import 'package:dio/dio.dart';

import '../models/common_response.dart';
import '../models/favorite_check_dto.dart';
import '../models/favorite_response_dto.dart';

class FavoriteApiService {
  FavoriteApiService(this._dio);

  final Dio _dio;

  Future<FavoriteResponseDto> addFavorite({required int movieId}) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v8/favorites',
      data: {'movieId': movieId},
    );
    final favorite = _result(response, 201, FavoriteResponseDto.fromJson);
    if (favorite.movieId != movieId) {
      throw StateError('등록한 영화 번호가 응답과 다릅니다.');
    }
    return favorite;
  }

  Future<FavoriteCheckDto> checkFavorite({required int movieId}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v8/favorites/$movieId',
    );
    return _result(
      response,
      200,
      (value) => FavoriteCheckDto.fromJson(value, movieId: movieId),
    );
  }

  Future<List<FavoriteResponseDto>> fetchMyFavorites() async {
    final response = await _dio.get<Map<String, dynamic>>('/v8/favorites');
    return _result(
      response,
      200,
      (value) =>
          (value as List<dynamic>).map(FavoriteResponseDto.fromJson).toList(),
    );
  }

  Future<void> deleteFavorite({required int movieId}) async {
    final response = await _dio.delete<Map<String, dynamic>>(
      '/v8/favorites/$movieId',
    );
    final data = response.data;
    if (response.statusCode != 200 ||
        data == null ||
        data['isSuccess'] != true ||
        !data.containsKey('result') ||
        data['result'] != null) {
      throw StateError('즐겨찾기 해제 응답을 확인하지 못했습니다.');
    }
  }

  T _result<T>(
    Response<Map<String, dynamic>> response,
    int status,
    T Function(Object?) parse,
  ) {
    if (response.statusCode != status || response.data == null) {
      throw StateError('즐겨찾기 응답을 확인하지 못했습니다.');
    }
    final body = CommonResponse<T>.fromJson(response.data!, parse);
    final result = body.result;
    if (!body.isSuccess || result == null) {
      throw StateError('즐겨찾기 결과가 없습니다.');
    }
    return result;
  }
}
