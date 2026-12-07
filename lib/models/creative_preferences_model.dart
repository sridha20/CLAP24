
class CreativePreferencesModel {
  final List<String> creativeRoles;
  final List<String> lookingFor;

  CreativePreferencesModel({
    this.creativeRoles = const [],
    this.lookingFor = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'creativeRoles': creativeRoles,
      'lookingFor': lookingFor,
    };
  }

  factory CreativePreferencesModel.fromMap(
    Map<String, dynamic> map,
  ) {
    return CreativePreferencesModel(
      creativeRoles: List<String>.from(
        map['creativeRoles'] ?? [],
      ),
      lookingFor: List<String>.from(
        map['lookingFor'] ?? [],
      ),
    );
  }
}

