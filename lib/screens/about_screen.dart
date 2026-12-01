import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/about_view_model.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const routePath = '/my/about';

  @override
  Widget build(BuildContext context) {
    final versionLabel = context.watch<AboutViewModel>().versionLabel;
    const background = Color(0xFFFDFCF8);
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        title: Text(
          '앱 정보',
          style: AppTextStyles.titleMedium.copyWith(
            color: AppColors.primary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 56, 24, 32),
        children: [
          Center(
            child: Image.asset(
              'assets/logos/movielog_logo.png',
              width: 84,
              height: 84,
            ),
          ),
          const SizedBox(height: 32),
          Text(
            'MovieLog',
            textAlign: TextAlign.center,
            style: AppTextStyles.titleLarge.copyWith(
              fontSize: 26,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '버전 $versionLabel',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.outline),
          ),
          const SizedBox(height: 36),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.inputBorder),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '영화 정보 · TMDB',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.primary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                SvgPicture.asset(
                  'assets/logos/tmdb_logo.svg',
                  width: 120,
                  semanticsLabel: 'TMDB 로고',
                ),
                const SizedBox(height: 20),
                Text(
                  'This product uses the TMDB API\nbut is not endorsed or certified\nby TMDB.',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.outline,
                    height: 1.75,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 36),
          Text(
            '오픈소스 라이선스',
            style: AppTextStyles.titleMedium.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () =>
                showLicensePage(context: context, applicationName: 'MovieLog'),
            child: Text(
              'Manrope · Material Icons',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.outline,
              ),
            ),
          ),
          const SizedBox(height: 36),
          Text(
            '영화 데이터·이미지 출처를 확인합니다.',
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.outline),
          ),
        ],
      ),
    );
  }
}
