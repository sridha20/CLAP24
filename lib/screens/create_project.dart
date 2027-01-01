import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/project_model.dart';
import '../models/user_model.dart';
import '../services/project_service.dart';

class CreateProjectScreen extends StatefulWidget {
  final UserModel currentUser;

  const CreateProjectScreen({super.key, required this.currentUser});

  @override
  State<CreateProjectScreen> createState() => _CreateProjectScreenState();
}

class _CreateProjectScreenState extends State<CreateProjectScreen> {
  static const Color purple = Color(0xFF704477);
  static const Color background = Color(0xFFF7F3F8);

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _durationController = TextEditingController();

  final _projectService = ProjectService();
  final _picker = ImagePicker();

  final List<XFile> _mediaFiles = [];

  String _category = 'Film & Video';
  String _projectType = 'Independent';
  String _status = 'Ongoing';

  bool _isSaving = false;

  final List<String> _categories = [
    'Film & Video',
    'Photography',
    'Music',
    'Design',
    'Animation',
    'Writing',
    'Theatre',
    'Other',
  ];

  Future<void> _pickImages() async {
    try {
      final images = await _picker.pickMultiImage(imageQuality: 85);

      if (images.isEmpty || !mounted) return;

      setState(() {
        for (final image in images) {
          if (_mediaFiles.length < 10) {
            _mediaFiles.add(image);
          }
        }
      });

      if (_mediaFiles.length >= 10 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You can add up to 10 images.')),
        );
      }
    } catch (e) {
      _showMessage('Could not select images: $e');
    }
  }

  Future<List<String>> _uploadMedia(String projectId) async {
    final urls = <String>[];

    for (var i = 0; i < _mediaFiles.length; i++) {
      final file = File(_mediaFiles[i].path);
      final reference = FirebaseStorage.instance
          .ref()
          .child('projects')
          .child(widget.currentUser.uid)
          .child(projectId)
          .child('image_$i.jpg');

      await reference.putFile(
        file,
        SettableMetadata(contentType: 'image/jpeg'),
      );

      urls.add(await reference.getDownloadURL());
    }

    return urls;
  }

  Future<void> _createProject() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final now = DateTime.now();

      final draft = ProjectModel(
        id: '',
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _category,
        projectType: _projectType,
        ownerId: widget.currentUser.uid,
        ownerName: widget.currentUser.fullName,
        ownerImageUrl: widget.currentUser.profileImageUrl,
        duration: _durationController.text.trim(),
        status: _status,
        createdAt: now,
        updatedAt: now,
      );

      // Create the Firestore document first to obtain its ID.
      final projectId = await _projectService.createProject(draft);

      // Upload selected images and attach their URLs to the project.
      if (_mediaFiles.isNotEmpty) {
        final urls = await _uploadMedia(projectId);
        await _projectService.updateProject(projectId, {
          'mediaUrls': urls,
          'mediaTypes': List<String>.filled(urls.length, 'image'),
        });
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your project has been created successfully!'),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      _showMessage('Could not create project. Please try again.');
      debugPrint('Create project error: $e');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        elevation: 0,
        foregroundColor: const Color(0xFF29212D),
        title: const Text(
          'Create a project',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHero(),
                const SizedBox(height: 24),
                _sectionTitle('Project details'),
                const SizedBox(height: 14),
                _fieldLabel('Project title'),
                _textField(
                  controller: _titleController,
                  hint: 'Give your project a memorable name',
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Please enter a project title'
                      : null,
                ),
                const SizedBox(height: 18),
                _fieldLabel('Description'),
                _textField(
                  controller: _descriptionController,
                  hint: 'Tell the community about your project...',
                  maxLines: 5,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Please add a project description'
                      : null,
                ),
                const SizedBox(height: 18),
                _fieldLabel('Category'),
                _dropdown(
                  value: _category,
                  items: _categories,
                  onChanged: (value) => setState(() => _category = value!),
                ),
                const SizedBox(height: 18),
                _fieldLabel('Project type'),
                _dropdown(
                  value: _projectType,
                  items: const [
                    'Independent',
                    'Personal',
                    'Academic',
                    'Commercial',
                    'Client project',
                  ],
                  onChanged: (value) => setState(() => _projectType = value!),
                ),
                const SizedBox(height: 26),
                _sectionTitle('Project media'),
                const SizedBox(height: 8),
                const Text(
                  'Add images to showcase your creative work.',
                  style: TextStyle(color: Colors.black54, fontSize: 13),
                ),
                const SizedBox(height: 14),
                _buildMediaPicker(),
                const SizedBox(height: 26),
                _sectionTitle('Timeline & status'),
                const SizedBox(height: 14),
                _fieldLabel('Project duration'),
                _textField(
                  controller: _durationController,
                  hint: 'e.g. 3 months, January – March 2027',
                ),
                const SizedBox(height: 18),
                _fieldLabel('Current status'),
                _dropdown(
                  value: _status,
                  items: const ['Ongoing', 'Completed', 'On hold', 'Upcoming'],
                  onChanged: (value) => setState(() => _status = value!),
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _createProject,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: purple,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: purple.withValues(alpha: 0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(17),
                      ),
                      elevation: 3,
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            height: 23,
                            width: 23,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Create project',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(width: 10),
                              Icon(Icons.arrow_forward_rounded),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xFF39283F), Color(0xFF704477), Color(0xFF9879A0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.movie_creation_outlined, color: Colors.white70, size: 32),
          SizedBox(height: 18),
          Text(
            'Every great creation\nstarts with an idea.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 25,
              height: 1.2,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Bring your work to the CLAP community.',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaPicker() {
    return Column(
      children: [
        InkWell(
          onTap: _pickImages,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 27),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: purple.withValues(alpha: 0.3),
                width: 1.2,
              ),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.add_photo_alternate_outlined,
                  color: purple,
                  size: 34,
                ),
                SizedBox(height: 9),
                Text(
                  'Add project images',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 4),
                Text(
                  'Select up to 10 images',
                  style: TextStyle(color: Colors.black45, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        if (_mediaFiles.isNotEmpty) ...[
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _mediaFiles.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemBuilder: (context, index) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(_mediaFiles[index].path),
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: InkWell(
                      onTap: () {
                        setState(() => _mediaFiles.removeAt(index));
                      },
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          color: Colors.white,
                          size: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w800,
        color: Color(0xFF29212D),
      ),
    );
  }

  Widget _fieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Color(0xFF443B48),
        ),
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String hint,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13, color: Colors.black38),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.all(16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: purple.withValues(alpha: 0.10)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: purple, width: 1.3),
        ),
      ),
    );
  }

  Widget _dropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: purple.withValues(alpha: 0.10)),
        ),
      ),
      items: items
          .map(
            (item) => DropdownMenuItem(
              value: item,
              child: Text(item, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }
}
