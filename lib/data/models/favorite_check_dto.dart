class FavoriteCheckDto {
  const FavoriteCheckDto({required this.movieId, required this.isFavorite});

  final int movieId;
  final bool isFavorite;

  factory FavoriteCheckDto.fromJson(Object? value, {required int movieId}) {
    if (value is! Map<String, dynamic> || value['isFavorite'] is! bool) {
      throw const FormatException('즐겨찾기 여부 응답 형식이 올바르지 않습니다.');
    }
    return FavoriteCheckDto(
      movieId: movieId,
      isFavorite: value['isFavorite'] as bool,
    );
  }
}
