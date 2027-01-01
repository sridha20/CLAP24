import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'models/post_model.dart';

class ProjectDetailsPage extends StatefulWidget {
  final PostModel post;

  const ProjectDetailsPage({
    super.key,
    required this.post,
  });

  @override
  State<ProjectDetailsPage> createState() => _ProjectDetailsPageState();
}

class _ProjectDetailsPageState extends State<ProjectDetailsPage> {
  static const Color _fallbackBackground = Color(0xFF3F2448);
  static const Color _accent = Color(0xFFBFA4C8);
  static const Color _white = Colors.white;

  final PageController _pageController = PageController();

  int _currentImageIndex = 0;
  Color _background = _fallbackBackground;

  PostModel get post => widget.post;

  List<String> get _galleryImages {
    return post.imageUrls
        .map((image) => image.trim())
        .where((image) => image.isNotEmpty)
        .toSet()
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _loadAdaptiveBackground();
  }

  @override
  void didUpdateWidget(covariant ProjectDetailsPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    final oldCover = oldWidget.post.imageUrls.isNotEmpty
        ? oldWidget.post.imageUrls.first
        : '';

    final newCover = post.imageUrls.isNotEmpty
        ? post.imageUrls.first
        : '';

    if (oldCover != newCover) {
      _background = _fallbackBackground;
      _loadAdaptiveBackground();
    }
  }

  Future<void> _loadAdaptiveBackground() async {
    final images = _galleryImages;
    if (images.isEmpty) return;

    final provider = NetworkImage(images.first);
    final stream = provider.resolve(const ImageConfiguration());

    final listener = ImageStreamListener(
      (ImageInfo imageInfo, bool synchronousCall) async {
        try {
          final data = await imageInfo.image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );

          if (data == null || !mounted) return;

          final bytes = data.buffer.asUint8List();
          final width = imageInfo.image.width;
          final height = imageInfo.image.height;

          int red = 0;
          int green = 0;
          int blue = 0;
          int count = 0;

          const step = 12;

          for (int y = 0; y < height; y += step) {
            for (int x = 0; x < width; x += step) {
              final index = (y * width + x) * 4;

              if (index + 2 >= bytes.length) continue;

              final alpha = bytes[index + 3] / 255;
              if (alpha < 0.5) continue;

              red += bytes[index];
              green += bytes[index + 1];
              blue += bytes[index + 2];
              count++;
            }
          }

          if (count == 0 || !mounted) return;

          final averageColor = Color.fromARGB(
            255,
            red ~/ count,
            green ~/ count,
            blue ~/ count,
          );

          final hsl = HSLColor.fromColor(averageColor);

          final adaptiveColor = hsl
              .withSaturation(hsl.saturation.clamp(0.28, 0.65))
              .withLightness(hsl.lightness.clamp(0.15, 0.25))
              .toColor();

          if (mounted) {
            setState(() => _background = adaptiveColor);
          }
        } catch (_) {
          // Keep the fallback background if the image cannot be sampled.
        }
      },
      onError: (Object error, StackTrace? stackTrace) {},
    );

    stream.addListener(listener);
  }

  Color get _bottomBackground =>
      Color.lerp(_background, Colors.black, 0.30)!;

  Widget _buildGallery() {
    final images = _galleryImages;

    if (images.isEmpty) {
      return Container(
        height: 390,
        color: _background,
        child: const Center(
          child: Icon(
            Icons.movie_creation_outlined,
            color: _accent,
            size: 64,
          ),
        ),
      );
    }

    return SizedBox(
      height: 390,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: images.length,
            onPageChanged: (index) {
              setState(() => _currentImageIndex = index);
            },
            itemBuilder: (context, index) {
              return Image.network(
                images[index],
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;

                  return Container(
                    color: _background,
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: _white,
                      ),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: _background,
                    child: const Icon(
                      Icons.image_not_supported_outlined,
                      color: _white,
                      size: 45,
                    ),
                  );
                },
              );
            },
          ),
          if (images.length > 1)
            Positioned(
              bottom: 18,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(images.length, (index) {
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _currentImageIndex == index ? 22 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: _currentImageIndex == index
                          ? _white
                          : _white.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  );
                }),
              ),
            ),
          Positioned(
            top: 45,
            left: 18,
            child: Material(
              color: Colors.black.withValues(alpha: 0.35),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.pop(context),
                child: const Padding(
                  padding: EdgeInsets.all(11),
                  child: Icon(
                    Icons.arrow_back,
                    color: _white,
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15, top: 28),
      child: Text(
        title,
        style: const TextStyle(
          color: _white,
          fontSize: 19,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildProjectInformation() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Project Information'),
        _detailRow('Project type', post.postType),
        _detailRow('Creator', post.creatorName),
        _detailRow(
          'Published',
          _formatDate(post.createdAt),
        ),
      ],
    );
  }

  Widget _detailRow(String label, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 17),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: TextStyle(
                color: _white.withValues(alpha: 0.62),
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: _white,
                fontSize: 14,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Widget _buildDescription() {
    if (post.content.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('About This Project'),
        Text(
          post.content,
          style: TextStyle(
            color: _white.withValues(alpha: 0.88),
            fontSize: 15,
            height: 1.7,
          ),
        ),
      ],
    );
  }

  Widget _buildTags() {
    if (post.tags.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Tags'),
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: post.tags.map((tag) {
            return Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 13,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                border: Border.all(
                  color: _accent.withValues(alpha: 0.5),
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '#$tag',
                style: const TextStyle(
                  color: _white,
                  fontSize: 13,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildEngagement() {
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Row(
        children: [
          const Icon(
            Icons.favorite_border,
            color: _accent,
            size: 19,
          ),
          const SizedBox(width: 7),
          Text(
            '${post.likeCount} likes',
            style: TextStyle(
              color: _white.withValues(alpha: 0.75),
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 22),
          const Icon(
            Icons.chat_bubble_outline,
            color: _accent,
            size: 18,
          ),
          const SizedBox(width: 7),
          Text(
            '${post.commentCount} comments',
            style: TextStyle(
              color: _white.withValues(alpha: 0.75),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        top: false,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                _background,
                _bottomBackground,
              ],
            ),
          ),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _buildGallery()),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(22, 25, 22, 40),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.postType.toUpperCase(),
                        style: const TextStyle(
                          color: _accent,
                          fontSize: 11,
                          letterSpacing: 2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        post.creatorName.isNotEmpty
                            ? post.creatorName
                            : 'Creative Project',
                        style: const TextStyle(
                          color: _white,
                          fontSize: 29,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      _buildDescription(),
                      _buildProjectInformation(),
                      _buildTags(),
                      _buildEngagement(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }
}
