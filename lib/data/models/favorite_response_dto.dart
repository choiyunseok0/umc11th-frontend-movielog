class FavoriteResponseDto {
  const FavoriteResponseDto({
    required this.favoriteId,
    required this.movieId,
    required this.createdAt,
  });

  final int favoriteId;
  final int movieId;
  final DateTime createdAt;

  factory FavoriteResponseDto.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('즐겨찾기 응답 형식이 올바르지 않습니다.');
    }
    return FavoriteResponseDto(
      favoriteId: (value['favoriteId'] as num).toInt(),
      movieId: (value['movieId'] as num).toInt(),
      createdAt: DateTime.parse(value['createdAt'] as String),
    );
  }
}
