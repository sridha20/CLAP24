import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/project_model.dart';

class ProjectService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _projects =>
      _firestore.collection('projects');

  Future<String> createProject(ProjectModel project) async {
    final reference = _projects.doc();

    final newProject = ProjectModel(
      id: reference.id,
      title: project.title,
      description: project.description,
      category: project.category,
      projectType: project.projectType,
      ownerId: project.ownerId,
      ownerName: project.ownerName,
      ownerImageUrl: project.ownerImageUrl,
      collaboratorIds: project.collaboratorIds,
      mediaUrls: project.mediaUrls,
      mediaTypes: project.mediaTypes,
      duration: project.duration,
      status: project.status,
      createdAt: project.createdAt,
      updatedAt: project.updatedAt,
    );

    await reference.set(newProject.toMap());
    return reference.id;
  }

  Future<ProjectModel?> getProject(String projectId) async {
    final snapshot = await _projects.doc(projectId).get();

    if (!snapshot.exists || snapshot.data() == null) return null;

    return ProjectModel.fromMap(snapshot.data()!);
  }

  Future<List<ProjectModel>> getProjectsByCreator(String ownerId) async {
    final snapshot = await _projects.where('ownerId', isEqualTo: ownerId).get();

    return snapshot.docs
        .map((doc) => ProjectModel.fromMap(doc.data()))
        .toList();
  }

  Future<void> updateProject(
    String projectId,
    Map<String, dynamic> updates,
  ) async {
    updates['updatedAt'] = FieldValue.serverTimestamp();
    await _projects.doc(projectId).update(updates);
  }

  Future<void> deleteProject(String projectId) async {
    await _projects.doc(projectId).delete();
  }

  Stream<List<ProjectModel>> watchProjectsByCreator(String ownerId) {
    return _projects
        .where('ownerId', isEqualTo: ownerId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => ProjectModel.fromMap(doc.data()))
              .toList(),
        );
  }

  Stream<List<ProjectModel>> watchAllProjects() {
    return _projects.snapshots().map((snapshot) {
      final projects = snapshot.docs
          .map((doc) => ProjectModel.fromMap(doc.data()))
          .toList();

      projects.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return projects;
    });
  }
}
