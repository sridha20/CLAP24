import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'models/opportunity_model.dart';

class OpportunityDetailsPage extends StatefulWidget {
  final OpportunityModel opportunity;
  final VoidCallback? onApply;

  const OpportunityDetailsPage({
    super.key,
    required this.opportunity,
    this.onApply,
  });

  @override
  State<OpportunityDetailsPage> createState() =>
      _OpportunityDetailsPageState();
}

class _OpportunityDetailsPageState
    extends State<OpportunityDetailsPage> {
  static const Color _fallbackBackground = Color(0xFF3F2448);
  static const Color _accent = Color(0xFFBFA4C8);
  static const Color _white = Colors.white;

  final PageController _pageController = PageController();

  int _currentImageIndex = 0;
  Color _background = _fallbackBackground;

  OpportunityModel get opportunity => widget.opportunity;

  List<String> get _galleryImages {
    final images = <String>[];

    if (opportunity.imageUrl.trim().isNotEmpty) {
      images.add(opportunity.imageUrl.trim());
    }

    for (final image in opportunity.galleryImageUrls) {
      final value = image.trim();
      if (value.isNotEmpty && !images.contains(value)) {
        images.add(value);
      }
    }

    return images;
  }

  @override
  void initState() {
    super.initState();
    _loadAdaptiveBackground();
  }

  @override
  void didUpdateWidget(covariant OpportunityDetailsPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.opportunity.imageUrl != opportunity.imageUrl) {
      _background = _fallbackBackground;
      _loadAdaptiveBackground();
    }
  }

  Future<void> _loadAdaptiveBackground() async {
    final images = _galleryImages;
    if (images.isEmpty) return;

    final provider = NetworkImage(images.first);
    final stream = provider.resolve(const ImageConfiguration());

    late final ImageStreamListener listener;

    listener = ImageStreamListener(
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

  String _formatDate(DateTime? date) {
    if (date == null) return '';

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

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
            child: _roundButton(
              icon: Icons.arrow_back,
              onTap: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _roundButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Icon(icon, color: _white, size: 22),
        ),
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

  Widget _buildRequirements() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Project Details'),
        _detailRow('Director', opportunity.directorName),
        _detailRow('Production', opportunity.productionName),
        _detailRow('Opportunity', opportunity.opportunityType),
        _detailRow(
          'Roles required',
          opportunity.rolesRequired.join(', '),
        ),
        _detailRow(
          'Location',
          opportunity.isRemote
              ? '${opportunity.location.isEmpty ? '' : '${opportunity.location} · '}Remote'
              : opportunity.location,
        ),
        _detailRow('Compensation', opportunity.compensation),
        _detailRow(
          'Start date',
          _formatDate(opportunity.projectStartDate),
        ),
        _detailRow(
          'End date',
          _formatDate(opportunity.projectEndDate),
        ),
        _sectionTitle('Requirements'),
        _detailRow('Experience', opportunity.experienceRequirement),
        _detailRow('Age limit', opportunity.ageLimit),
        _detailRow('Gender', opportunity.genderRequirement),
        _detailRow(
          'Application deadline',
          _formatDate(opportunity.applicationDeadline),
        ),
      ],
    );
  }

  Widget _buildDescription() {
    if (opportunity.description.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('About the Project'),
        Text(
          opportunity.description,
          style: TextStyle(
            color: _white.withValues(alpha: 0.88),
            fontSize: 15,
            height: 1.7,
          ),
        ),
      ],
    );
  }

  Widget _buildAdditionalInformation() {
    if (opportunity.additionalInformation.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Additional Information'),
        Text(
          opportunity.additionalInformation,
          style: TextStyle(
            color: _white.withValues(alpha: 0.88),
            fontSize: 15,
            height: 1.7,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isOpen = opportunity.status.toLowerCase() == 'open';

    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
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
                      padding: const EdgeInsets.fromLTRB(22, 25, 22, 35),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              opportunity.opportunityType.toUpperCase(),
                              style: const TextStyle(
                                color: _accent,
                                fontSize: 11,
                                letterSpacing: 2,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              opportunity.title,
                              style: const TextStyle(
                                color: _white,
                                fontSize: 29,
                                height: 1.2,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Icon(
                                  opportunity.isRemote
                                      ? Icons.public
                                      : Icons.location_on_outlined,
                                  color: _accent,
                                  size: 17,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    opportunity.isRemote
                                        ? 'Remote${opportunity.location.isEmpty ? '' : ' · ${opportunity.location}'}'
                                        : opportunity.location,
                                    style: TextStyle(
                                      color: _white.withValues(alpha: 0.72),
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            _buildDescription(),
                            _buildRequirements(),
                            _buildAdditionalInformation(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isOpen)
              Container(
                padding: const EdgeInsets.fromLTRB(22, 13, 22, 25),
                decoration: BoxDecoration(
                  color: _bottomBackground,
                  border: Border(
                    top: BorderSide(
                      color: _white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 53,
                  child: ElevatedButton(
                    onPressed: widget.onApply,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _white,
                      foregroundColor: _background,
                      disabledBackgroundColor:
                          _white.withValues(alpha: 0.55),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Apply Now',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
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
