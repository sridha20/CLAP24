import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'models/user_model.dart';
import 'models/opportunity_model.dart';
import 'models/post_model.dart';
import 'services/opportunity_service.dart';
import 'services/post_service.dart';
import 'services/project_service.dart';
import 'models/project_model.dart';
import 'pages_opportunity_details.dart';
import 'pages_project_details.dart';

const Color purple = Color(0xFF704477);
const Color _purple = Color(0xFF704477);
const Color _background = Colors.white;
const Color _muted = Color(0xFF85858F);
const Color _softPurple = Color(0xFFF7F3F8);

class ExplorePage extends StatefulWidget {
  final UserModel currentUser;

  const ExplorePage({super.key, required this.currentUser});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final TextEditingController _searchController = TextEditingController();
  final OpportunityService _opportunityService = OpportunityService();
  final PostService _postService = PostService();
  final ProjectService _projectService = ProjectService();

  String _searchText = '';

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _talentStream;

  final List<Map<String, dynamic>> _demoTalent = [
    {
      'fullName': 'Aarav Mehta',
      'primaryRole': 'Actor',
      'city': 'Hyderabad',
      'bio': 'Actor passionate about cinema and storytelling.',
      'profileImageUrl':
          'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=800',
      'creativeRoles': ['Actor'],
      'skills': ['Acting', 'Screen presence'],
    },
    {
      'fullName': 'Mira Kapoor',
      'primaryRole': 'Director',
      'city': 'Mumbai',
      'bio': 'Independent filmmaker exploring new stories.',
      'profileImageUrl':
          'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=800',
      'creativeRoles': ['Director'],
      'skills': ['Direction', 'Visual storytelling'],
    },
    {
      'fullName': 'Rohan Das',
      'primaryRole': 'Writer',
      'city': 'Hyderabad',
      'bio': 'Writer interested in short films and screenplays.',
      'profileImageUrl':
          'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=800',
      'creativeRoles': ['Writer', 'Screenplay'],
      'skills': ['Writing', 'Screenplay'],
    },
    {
      'fullName': 'Ananya Rao',
      'primaryRole': 'Background Dancer',
      'city': 'Bengaluru',
      'bio': 'Dancer with a love for performance and movement.',
      'profileImageUrl':
          'https://images.unsplash.com/photo-1531123897727-8f129e1688ce?w=800',
      'creativeRoles': ['Background Dancer'],
      'skills': ['Dance', 'Performance'],
    },
    {
      'fullName': 'Kabir Shah',
      'primaryRole': 'Cinematographer',
      'city': 'Chennai',
      'bio': 'Visual storyteller behind the camera.',
      'profileImageUrl':
          'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=800',
      'creativeRoles': ['Cinematographer'],
      'skills': ['Camera', 'Lighting'],
    },
  ];

  final List<Map<String, dynamic>> _demoOpportunities = [
    {
      'title': 'Actors Required for a Short Film',
      'description': 'A student film project looking for passionate performers for lead and supporting roles.',
      'opportunityType': 'Casting',
      'rolesRequired': ['Actor', 'Actress'],
      'location': 'Hyderabad',
      'compensation': 'Project-based',
      'isRemote': false,
      'imageUrl':
          'https://images.unsplash.com/photo-1485846234645-a62644f84728?w=1000',
    },
    {
      'title': 'Assistant Director – Indie Film',
      'description': 'Join a fictional independent film project and gain hands-on experience on set.',
      'opportunityType': 'Film Project',
      'rolesRequired': ['Director', 'Assistant Director'],
      'location': 'Hyderabad',
      'compensation': 'To be discussed',
      'isRemote': false,
      'imageUrl':
          'https://images.unsplash.com/photo-1478720568477-152d9b164e26?w=1000',
    },
    {
      'title': 'Screenplay Writer Collaboration',
      'description': 'Looking for creative writers to collaborate on an original short-film screenplay.',
      'opportunityType': 'Collaboration',
      'rolesRequired': ['Writer', 'Screenplay'],
      'location': 'Remote',
      'compensation': 'Collaboration',
      'isRemote': true,
      'imageUrl':
          'https://images.unsplash.com/photo-1455390582262-044cdead277a?w=1000',
    },
  ];

  final List<Map<String, dynamic>> _demoProjects = [
    {
      'postType': 'SHORT FILM',
      'content': 'Behind the scenes of an independent short-film concept.',
      'creatorName': 'CLAP Demo Creator',
      'imageUrl':
          'https://images.unsplash.com/photo-1485846234645-a62644f84728?w=1000',
      'likeCount': 128,
    },
    {
      'postType': 'PHOTOGRAPHY',
      'content': 'A creative portrait series exploring light and expression.',
      'creatorName': 'CLAP Demo Creator',
      'imageUrl':
          'https://images.unsplash.com/photo-1516035069371-29a1b244cc32?w=1000',
      'likeCount': 96,
    },
    {
      'postType': 'DANCE',
      'content': 'A choreography concept inspired by movement and music.',
      'creatorName': 'CLAP Demo Creator',
      'imageUrl':
          'https://images.unsplash.com/photo-1504609813442-a8924e83f76e?w=1000',
      'likeCount': 84,
    },
  ];

  @override
  void initState() {
    super.initState();

    _talentStream = FirebaseFirestore.instance
        .collection('publicProfiles')
        .where('visibility', isEqualTo: 'public')
        .limit(30)
        .snapshots();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _normalise(String value) => value.trim().toLowerCase();

  bool _matchesSearch(List<String> values) {
    if (_searchText.isEmpty) return true;

    final query = _normalise(_searchText);
    return values.any((value) => _normalise(value).contains(query));
  }

  List<Map<String, dynamic>> _filteredDemoTalent() {
    return _demoTalent.where((data) {
      return _matchesSearch([
        data['fullName'].toString(),
        data['primaryRole'].toString(),
        data['bio'].toString(),
        data['city'].toString(),
        ...List<String>.from(data['creativeRoles']),
        ...List<String>.from(data['skills']),
      ]);
    }).toList();
  }

  List<Map<String, dynamic>> _filteredDemoOpportunities({bool limit = true}) {
    final roles = [
      widget.currentUser.primaryRole,
      ...widget.currentUser.creativeRoles,
    ].map(_normalise).where((value) => value.isNotEmpty).toSet();

    final interests = [
      ...widget.currentUser.lookingFor,
      ...widget.currentUser.preferredProjectTypes,
    ].map(_normalise).where((value) => value.isNotEmpty).toSet();

    final results = _demoOpportunities.where((item) {
      return _matchesSearch([
        item['title'].toString(),
        item['description'].toString(),
        item['opportunityType'].toString(),
        item['location'].toString(),
        item['compensation'].toString(),
        ...List<String>.from(item['rolesRequired']),
      ]);
    }).toList();

    int score(Map<String, dynamic> item) {
      int total = 0;

      for (final role in List<String>.from(item['rolesRequired'])) {
        final normalRole = _normalise(role);
        if (roles.any(
          (userRole) =>
              userRole == normalRole ||
              userRole.contains(normalRole) ||
              normalRole.contains(userRole),
        )) {
          total += 3;
        }
      }

      final type = _normalise(item['opportunityType'].toString());
      if (interests.any(
        (interest) => type.contains(interest) || interest.contains(type),
      )) {
        total += 2;
      }

      return total;
    }

    results.sort((a, b) => score(b).compareTo(score(a)));

    return limit ? results.take(3).toList() : results;
  }

  List<Map<String, dynamic>> _filteredDemoProjects({bool limit = true}) {
    final results = _demoProjects.where((project) {
      return _matchesSearch([
        project['postType'].toString(),
        project['content'].toString(),
        project['creatorName'].toString(),
      ]);
    }).toList();

    results.sort(
      (a, b) => (b['likeCount'] as int).compareTo(a['likeCount'] as int),
    );

    return limit ? results.take(3).toList() : results;
  }

  List<OpportunityModel> _recommendedOpportunities(
    List<OpportunityModel> opportunities, {
    bool limit = true,
  }) {
    final userRoles = [
      widget.currentUser.primaryRole,
      ...widget.currentUser.creativeRoles,
    ].map(_normalise).where((value) => value.isNotEmpty).toSet();

    final interests = [
      ...widget.currentUser.lookingFor,
      ...widget.currentUser.preferredProjectTypes,
    ].map(_normalise).where((value) => value.isNotEmpty).toSet();

    final sorted = [...opportunities];

    sorted.sort((a, b) {
      return _opportunityScore(
        b,
        userRoles,
        interests,
      ).compareTo(_opportunityScore(a, userRoles, interests));
    });

    final filtered = sorted.where((opportunity) {
      if (_searchText.isEmpty) return true;

      return _matchesSearch([
        opportunity.title,
        opportunity.description,
        opportunity.opportunityType,
        opportunity.location,
        opportunity.compensation,
        ...opportunity.rolesRequired,
      ]);
    }).toList();

    return limit ? filtered.take(3).toList() : filtered;
  }

  int _opportunityScore(
    OpportunityModel opportunity,
    Set<String> roles,
    Set<String> interests,
  ) {
    int score = 0;

    for (final role in opportunity.rolesRequired) {
      final normalRole = _normalise(role);

      if (roles.any(
        (userRole) =>
            userRole == normalRole ||
            userRole.contains(normalRole) ||
            normalRole.contains(userRole),
      )) {
        score += 3;
      }
    }

    final type = _normalise(opportunity.opportunityType);

    if (interests.any(
      (interest) => type.contains(interest) || interest.contains(type),
    )) {
      score += 2;
    }

    return score;
  }

  List<PostModel> _trendingPosts(List<PostModel> posts, {bool limit = true}) {
    final filtered = posts.where((post) {
      if (_searchText.isEmpty) return true;

      return _matchesSearch([
        post.creatorName,
        post.content,
        post.postType,
        ...post.tags,
      ]);
    }).toList();

    filtered.sort((a, b) {
      final scoreA = a.likeCount + (a.commentCount * 2);
      final scoreB = b.likeCount + (b.commentCount * 2);
      return scoreB.compareTo(scoreA);
    });

    return limit ? filtered.take(3).toList() : filtered;
  }

  void _openSeeAll({
    required String title,
    required String subtitle,
    required Stream<List<dynamic>> stream,
    required List<dynamic> demoItems,
    required Widget Function(dynamic item) cardBuilder,
    required List<String> Function(dynamic item) searchValues,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _SeeAllPage(
          title: title,
          subtitle: subtitle,
          stream: stream,
          demoItems: demoItems,
          cardBuilder: cardBuilder,
          searchValues: searchValues,
        ),
      ),
    );
  }

  void _openAllTalent() {
    _openSeeAll(
      title: 'All Talents',
      subtitle: 'Discover creative people in the CLAP community.',
      stream: _talentStream.map(
        (snapshot) => snapshot.docs.map((doc) => doc.data()).toList(),
      ),
      demoItems: _demoTalent,
      cardBuilder: (item) => _TalentCard(data: item as Map<String, dynamic>),
      searchValues: (item) {
        final data = item as Map<String, dynamic>;
        return [
          data['fullName']?.toString() ?? '',
          data['primaryRole']?.toString() ?? '',
          data['bio']?.toString() ?? '',
          data['city']?.toString() ?? '',
          ...(data['creativeRoles'] is List
              ? List<String>.from(data['creativeRoles'])
              : <String>[]),
          ...(data['skills'] is List
              ? List<String>.from(data['skills'])
              : <String>[]),
        ];
      },
    );
  }

  void _openAllOpportunities() {
    _openSeeAll(
      title: 'All Opportunities',
      subtitle: 'Explore creative opportunities and collaborations.',
      stream: _opportunityService.getOpenOpportunities().map(
        (items) => _recommendedOpportunities(items, limit: false),
      ),
      demoItems: _filteredDemoOpportunities(limit: false),
      cardBuilder: (item) {
        if (item is OpportunityModel) {
          return _OpportunityExploreCard(opportunity: item);
        }
        return _DemoOpportunityCard(data: item as Map<String, dynamic>);
      },
      searchValues: (item) {
        if (item is OpportunityModel) {
          return [
            item.title,
            item.description,
            item.opportunityType,
            item.location,
            item.compensation,
            ...item.rolesRequired,
          ];
        }
        final data = item as Map<String, dynamic>;
        return [
          data['title'].toString(),
          data['description'].toString(),
          data['opportunityType'].toString(),
          data['location'].toString(),
          data['compensation'].toString(),
          ...List<String>.from(data['rolesRequired']),
        ];
      },
    );
  }

  void _openAllProjects() {
    _openSeeAll(
      title: 'Trending Projects',
      subtitle: 'Explore creative work getting noticed in the community.',
      stream: _postService.getPostsFeed().map(
        (items) => _trendingPosts(items, limit: false),
      ),
      demoItems: _filteredDemoProjects(limit: false),
      cardBuilder: (item) {
        if (item is PostModel) {
          return _TrendingProjectCard(post: item);
        }
        return _DemoTrendingProjectCard(data: item as Map<String, dynamic>);
      },
      searchValues: (item) {
        if (item is PostModel) {
          return [item.creatorName, item.content, item.postType, ...item.tags];
        }
        final data = item as Map<String, dynamic>;
        return [
          data['postType'].toString(),
          data['content'].toString(),
          data['creatorName'].toString(),
        ];
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _background,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Explore',
                    style: TextStyle(
                      fontSize: 29,
                      fontWeight: FontWeight.w800,
                      color: _purple,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Discover your next creative connection.',
                    style: TextStyle(fontSize: 14, color: _muted),
                  ),
                  const SizedBox(height: 22),
                  _buildSearchField(),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(child: _buildTalentSection()),
          SliverToBoxAdapter(child: _buildOpportunitySection()),
          SliverToBoxAdapter(child: _buildCommunityProjectsSection()),
          SliverToBoxAdapter(child: _buildTrendingSection()),
          const SliverToBoxAdapter(child: SizedBox(height: 30)),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: (value) => setState(() => _searchText = value),
      decoration: InputDecoration(
        hintText: 'Search people, projects, opportunities...',
        hintStyle: const TextStyle(color: _muted, fontSize: 12),
        prefixIcon: const Icon(Icons.search_rounded, color: _purple),
        suffixIcon: _searchText.isNotEmpty
            ? IconButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchText = '');
                },
                icon: const Icon(Icons.close),
              )
            : null,
        filled: true,
        fillColor: _softPurple,
        contentPadding: const EdgeInsets.symmetric(vertical: 17),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE8DDEB)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _purple, width: 1.3),
        ),
      ),
    );
  }

  Widget _buildSectionHeading(
    String title, {
    String? subtitle,
    required VoidCallback onSeeAll,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 25, 20, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: _purple,
                    letterSpacing: -0.3,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                ],
              ],
            ),
          ),
          TextButton(
            onPressed: onSeeAll,
            style: TextButton.styleFrom(
              foregroundColor: _purple,
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'See all',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                ),
                SizedBox(width: 3),
                Icon(Icons.arrow_forward_rounded, size: 15),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTalentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeading(
          'Talent Spotlight',
          subtitle: 'Meet creatives in the CLAP community.',
          onSeeAll: _openAllTalent,
        ),
        SizedBox(
          height: 220,
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _talentStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                debugPrint('EXPLORE TALENT ERROR: ${snapshot.error}');
                return _talentDemoRow();
              }

              if (snapshot.connectionState == ConnectionState.waiting) {
                return _loadingRow();
              }

              final profiles = snapshot.data?.docs ?? [];

              final filteredProfiles = profiles.where((document) {
                final data = document.data();

                return _matchesSearch([
                  data['fullName']?.toString() ?? '',
                  data['primaryRole']?.toString() ?? '',
                  data['bio']?.toString() ?? '',
                  data['city']?.toString() ?? '',
                  ...(data['creativeRoles'] is List
                      ? List<String>.from(data['creativeRoles'])
                      : <String>[]),
                  ...(data['skills'] is List
                      ? List<String>.from(data['skills'])
                      : <String>[]),
                ]);
              }).toList();

              if (filteredProfiles.isEmpty) {
                return _talentDemoRow();
              }

              return ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: filteredProfiles.length,
                separatorBuilder: (_, _) => const SizedBox(width: 13),
                itemBuilder: (context, index) {
                  return _TalentCard(data: filteredProfiles[index].data());
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _talentDemoRow() {
    final profiles = _filteredDemoTalent();

    if (profiles.isEmpty) {
      return _sectionMessage(
        'No matching talent found.',
        icon: Icons.people_outline,
      );
    }

    return SizedBox(
      height: 220,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: profiles.length,
        separatorBuilder: (_, _) => const SizedBox(width: 13),
        itemBuilder: (context, index) {
          return _TalentCard(data: profiles[index], isDemo: true);
        },
      ),
    );
  }

  Widget _buildOpportunitySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeading(
          'Recommended Opportunities',
          subtitle: 'Find opportunities that match your creative goals.',
          onSeeAll: _openAllOpportunities,
        ),
        StreamBuilder<List<OpportunityModel>>(
          stream: _opportunityService.getOpenOpportunities(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              debugPrint('EXPLORE OPPORTUNITIES ERROR: ${snapshot.error}');
              return _opportunityDemoList();
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return _loadingColumn();
            }

            final opportunities = snapshot.data ?? [];
            final recommended = _recommendedOpportunities(opportunities);

            if (recommended.isEmpty) {
              return _opportunityDemoList();
            }

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: recommended.map((opportunity) {
                  return _OpportunityExploreCard(opportunity: opportunity);
                }).toList(),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _opportunityDemoList() {
    final opportunities = _filteredDemoOpportunities();

    if (opportunities.isEmpty) {
      return _sectionMessage(
        'No matching opportunities found.',
        icon: Icons.work_outline,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: opportunities.map((item) {
          return _DemoOpportunityCard(data: item);
        }).toList(),
      ),
    );
  }

  Widget _buildCommunityProjectsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 25, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Community Projects',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _purple,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Discover creative projects shared by the community.',
                style: TextStyle(fontSize: 13, color: _muted),
              ),
            ],
          ),
        ),
        StreamBuilder<List<ProjectModel>>(
          stream: _projectService.watchAllProjects(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              debugPrint('COMMUNITY PROJECTS ERROR: ${snapshot.error}');
              return _sectionMessage(
                'Unable to load community projects.',
                icon: Icons.error_outline,
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return _loadingColumn();
            }

            final query = _searchText.trim().toLowerCase();
            final projects = (snapshot.data ?? []).where((project) {
              if (query.isEmpty) return true;

              return [
                project.title,
                project.description,
                project.category,
                project.projectType,
                project.ownerName,
              ].any((value) => value.toLowerCase().contains(query));
            }).toList();

            if (projects.isEmpty) {
              return _sectionMessage(
                query.isEmpty
                    ? 'No community projects have been shared yet.'
                    : 'No matching community projects found.',
                icon: Icons.movie_creation_outlined,
              );
            }

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: projects.map(_communityProjectCard).toList(),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _communityProjectCard(ProjectModel project) {
    final hasImage =
        project.mediaUrls.isNotEmpty &&
        project.mediaUrls.first.trim().isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _softPurple),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasImage)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(17),
              ),
              child: Image.network(
                project.mediaUrls.first,
                width: double.infinity,
                height: 175,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  height: 130,
                  color: _softPurple,
                  child: const Center(
                    child: Icon(
                      Icons.image_not_supported_outlined,
                      color: _purple,
                      size: 35,
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        project.title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: _purple,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _softPurple,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        project.status,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _purple,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  '${project.category} • ${project.projectType}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: _muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (project.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    project.description,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: Colors.black87,
                    ),
                  ),
                ],
                const SizedBox(height: 13),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: _softPurple,
                      backgroundImage: project.ownerImageUrl.isNotEmpty
                          ? NetworkImage(project.ownerImageUrl)
                          : null,
                      child: project.ownerImageUrl.isEmpty
                          ? const Icon(
                              Icons.person_outline,
                              size: 17,
                              color: _purple,
                            )
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        project.ownerName.isEmpty
                            ? 'Community creator'
                            : project.ownerName,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrendingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeading(
          'Trending Projects',
          subtitle: 'Creative work getting noticed in the community.',
          onSeeAll: _openAllProjects,
        ),
        StreamBuilder<List<PostModel>>(
          stream: _postService.getPostsFeed(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              debugPrint('EXPLORE POSTS ERROR: ${snapshot.error}');
              return _trendingDemoList();
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return _loadingColumn();
            }

            final posts = snapshot.data ?? [];
            final trending = _trendingPosts(posts);

            if (trending.isEmpty) {
              return _trendingDemoList();
            }

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: trending.map((post) {
                  return _TrendingProjectCard(post: post);
                }).toList(),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _trendingDemoList() {
    final projects = _filteredDemoProjects();

    if (projects.isEmpty) {
      return _sectionMessage(
        'No matching projects found.',
        icon: Icons.movie_outlined,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: projects.map((project) {
          return _DemoTrendingProjectCard(data: project);
        }).toList(),
      ),
    );
  }

  Widget _loadingRow() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(25),
        child: CircularProgressIndicator(color: _purple),
      ),
    );
  }

  Widget _loadingColumn() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Center(child: CircularProgressIndicator(color: _purple)),
    );
  }

  Widget _sectionMessage(String message, {required IconData icon}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: _softPurple,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon, color: _purple, size: 27),
            const SizedBox(height: 9),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

// Dedicated See All page, shared by talents, opportunities and projects.

class _SeeAllPage extends StatefulWidget {
  final String title;
  final String subtitle;
  final Stream<List<dynamic>> stream;
  final List<dynamic> demoItems;
  final Widget Function(dynamic item) cardBuilder;
  final List<String> Function(dynamic item) searchValues;

  const _SeeAllPage({
    required this.title,
    required this.subtitle,
    required this.stream,
    required this.demoItems,
    required this.cardBuilder,
    required this.searchValues,
  });

  @override
  State<_SeeAllPage> createState() => _SeeAllPageState();
}

class _SeeAllPageState extends State<_SeeAllPage> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<dynamic> _filter(List<dynamic> items) {
    if (_query.trim().isEmpty) return items;

    final query = _query.trim().toLowerCase();

    return items.where((item) {
      return widget
          .searchValues(item)
          .any((value) => value.toLowerCase().contains(query));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _purple,
        elevation: 0,
        surfaceTintColor: Colors.white,
        title: Text(
          widget.title,
          style: const TextStyle(
            color: _purple,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.subtitle,
                  style: const TextStyle(color: _muted, fontSize: 13),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: 'Search ${widget.title.toLowerCase()}...',
                    hintStyle: const TextStyle(color: _muted, fontSize: 12),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: _purple,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close),
                          )
                        : null,
                    filled: true,
                    fillColor: _softPurple,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: const BorderSide(color: Color(0xFFE8DDEB)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: const BorderSide(color: _purple),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<dynamic>>(
              stream: widget.stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  debugPrint('SEE ALL PAGE ERROR: ${snapshot.error}');
                  return _buildList(_filter(widget.demoItems));
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: _purple),
                  );
                }

                final items = snapshot.data ?? [];

                if (items.isEmpty) {
                  return _buildList(_filter(widget.demoItems));
                }

                return _buildList(_filter(items));
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<dynamic> items) {
    if (items.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.search_off_rounded, size: 38, color: _purple),
              SizedBox(height: 12),
              Text(
                'No matching results found.',
                style: TextStyle(color: _muted, fontSize: 14),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 5, 20, 25),
      itemCount: items.length,
      itemBuilder: (context, index) {
        return widget.cardBuilder(items[index]);
      },
    );
  }
}

// Full-photo talent cards.

class _TalentCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool isDemo;

  const _TalentCard({required this.data, this.isDemo = false});

  @override
  Widget build(BuildContext context) {
    final name = data['fullName']?.toString() ?? 'CLAP Member';
    final role = data['primaryRole']?.toString() ?? 'Creative';
    final imageUrl = data['profileImageUrl']?.toString() ?? '';

    return Container(
      width: 150,
      decoration: BoxDecoration(
        color: const Color(0xFFE8E0EA),
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _PhotoBackground(imageUrl: imageUrl),
          const _BottomPhotoGradient(),
          Positioned(
            left: 12,
            right: 10,
            bottom: 13,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    shadows: [Shadow(color: Colors.black45, blurRadius: 8)],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  role,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    shadows: [Shadow(color: Colors.black45, blurRadius: 8)],
                  ),
                ),
                if (isDemo) ...[
                  const SizedBox(height: 5),
                  const Text(
                    'DEMO PROFILE',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Opportunity cards.

class _DemoOpportunityCard extends StatelessWidget {
  final Map<String, dynamic> data;

  const _DemoOpportunityCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final location = data['isRemote'] == true
        ? 'Remote'
        : data['location'].toString();

    final now = DateTime.now();

    final demoOpportunity = OpportunityModel(
      id: 'demo-opportunity',
      createdBy: 'demo',
      title: data['title'].toString(),
      description: data['description'].toString(),
      opportunityType: data['opportunityType'].toString(),
      rolesRequired: List<String>.from(data['rolesRequired']),
      location: data['location'].toString(),
      compensation: data['compensation'].toString(),
      isRemote: data['isRemote'] == true,
      createdAt: now,
      updatedAt: now,
      imageUrl: data['imageUrl'].toString(),
    );

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                OpportunityDetailsPage(opportunity: demoOpportunity),
          ),
        );
      },
      child: _PhotoFeedCard(
        imageUrl: data['imageUrl']?.toString() ?? '',
        height: 190,
        margin: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              data['title'].toString(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                height: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 14,
                  color: Colors.white,
                ),
                const SizedBox(width: 4),
                Text(
                  location,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                const Text(
                  'DEMO',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OpportunityExploreCard extends StatelessWidget {
  final OpportunityModel opportunity;

  const _OpportunityExploreCard({required this.opportunity});

  @override
  Widget build(BuildContext context) {
    final location = opportunity.isRemote
        ? 'Remote'
        : opportunity.location.isEmpty
        ? 'Location not specified'
        : opportunity.location;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OpportunityDetailsPage(opportunity: opportunity),
          ),
        );
      },
      child: _PhotoFeedCard(
        imageUrl: _opportunityImage(opportunity),
        height: 190,
        margin: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              opportunity.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                height: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 14,
                  color: Colors.white,
                ),
                const SizedBox(width: 4),
                Text(
                  location,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _opportunityImage(OpportunityModel opportunity) {
    if (opportunity.imageUrl.trim().isNotEmpty) {
      return opportunity.imageUrl;
    }

    return 'https://images.unsplash.com/photo-1485846234645-a62644f84728?w=1000';
  }
}

// Trending project cards.

class _DemoTrendingProjectCard extends StatelessWidget {
  final Map<String, dynamic> data;

  const _DemoTrendingProjectCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    final demoPost = PostModel(
      id: 'demo-project',
      createdBy: 'demo',
      creatorName: data['creatorName'].toString(),
      content: data['content'].toString(),
      imageUrls: [data['imageUrl'].toString()],
      postType: data['postType'].toString(),
      createdAt: now,
      updatedAt: now,
      likeCount: data['likeCount'] as int,
    );

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ProjectDetailsPage(post: demoPost)),
        );
      },
      child: _PhotoFeedCard(
        imageUrl: data['imageUrl']?.toString() ?? '',
        height: 205,
        margin: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              data['postType'].toString(),
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              data['content'].toString(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                height: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'CLAP Demo Creator  ·  ${data['likeCount']} likes  ·  DEMO',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendingProjectCard extends StatelessWidget {
  final PostModel post;

  const _TrendingProjectCard({required this.post});

  @override
  Widget build(BuildContext context) {
    final imageUrl = post.imageUrls.isNotEmpty ? post.imageUrls.first : '';

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ProjectDetailsPage(post: post)),
        );
      },
      child: _PhotoFeedCard(
        imageUrl: imageUrl,
        height: 205,
        margin: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              post.postType.toUpperCase(),
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              post.content.isEmpty ? 'Creative project' : post.content,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                height: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              '${post.creatorName}  ·  ${post.likeCount} likes',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Shared photo-card layout.

class _PhotoFeedCard extends StatelessWidget {
  final String imageUrl;
  final double height;
  final EdgeInsetsGeometry margin;
  final Widget child;

  const _PhotoFeedCard({
    required this.imageUrl,
    required this.height,
    required this.margin,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      margin: margin,
      decoration: BoxDecoration(
        color: const Color(0xFFE8E0EA),
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _PhotoBackground(imageUrl: imageUrl),
          const _BottomPhotoGradient(),
          Positioned(left: 16, right: 16, bottom: 15, child: child),
        ],
      ),
    );
  }
}

class _PhotoBackground extends StatelessWidget {
  final String imageUrl;

  const _PhotoBackground({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) {
      return _placeholder();
    }

    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stackTrace) => _placeholder(),
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          color: const Color(0xFFE8E0EA),
          alignment: Alignment.center,
          child: const CircularProgressIndicator(
            color: _purple,
            strokeWidth: 2,
          ),
        );
      },
    );
  }

  Widget _placeholder() {
    return Container(
      color: const Color(0xFFE8E0EA),
      alignment: Alignment.center,
      child: const Icon(Icons.image_outlined, size: 38, color: _purple),
    );
  }
}

class _BottomPhotoGradient extends StatelessWidget {
  const _BottomPhotoGradient();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Color(0x16000000), Color(0xB8000000)],
          stops: [0.35, 0.65, 1],
        ),
      ),
    );
  }
}
