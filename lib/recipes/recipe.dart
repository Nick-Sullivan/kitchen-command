/// A group of instructions, optionally under a heading such as "For the
/// sauce". Recipes without sections have a single group with no name.
class StepGroup {
  const StepGroup({this.name, required this.steps});

  final String? name;
  final List<String> steps;

  Map<String, dynamic> toJson() => {
    if (name != null) 'name': name,
    'steps': steps,
  };

  factory StepGroup.fromJson(Map<String, dynamic> json) => StepGroup(
    name: json['name'] as String?,
    steps: List<String>.from(json['steps'] as List),
  );
}

class Recipe {
  const Recipe({
    required this.id,
    this.sourceUrl,
    required this.title,
    this.author,
    this.description,
    this.yield,
    this.totalTime,
    this.prepTime,
    this.cookTime,
    required this.ingredients,
    required this.stepGroups,
    this.imageUrl,
    this.imagePath,
    required this.savedAt,
    this.folders = const [],
  });

  final String id;

  /// The page it was saved from; null for recipes you wrote yourself.
  final String? sourceUrl;
  final String title;
  final String? author;
  final String? description;
  final String? yield;
  final Duration? totalTime;
  final Duration? prepTime;
  final Duration? cookTime;
  final List<String> ingredients;
  final List<StepGroup> stepGroups;

  /// Where the photo came from; kept so it can be downloaded again.
  final String? imageUrl;

  /// The photo saved on the phone, so it shows offline.
  final String? imagePath;
  final DateTime savedAt;

  /// The folders it's filed in; a recipe can be in several.
  final List<String> folders;

  List<String> get allSteps => [for (final g in stepGroups) ...g.steps];

  bool get isComplete => ingredients.isNotEmpty && allSteps.isNotEmpty;

  Recipe copyWith({
    String? id,
    String? imagePath,
    DateTime? savedAt,
    List<String>? folders,
  }) => Recipe(
    id: id ?? this.id,
    sourceUrl: sourceUrl,
    title: title,
    author: author,
    description: description,
    yield: yield,
    totalTime: totalTime,
    prepTime: prepTime,
    cookTime: cookTime,
    ingredients: ingredients,
    stepGroups: stepGroups,
    imageUrl: imageUrl,
    imagePath: imagePath ?? this.imagePath,
    savedAt: savedAt ?? this.savedAt,
    folders: folders ?? this.folders,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    if (sourceUrl != null) 'sourceUrl': sourceUrl,
    'title': title,
    if (author != null) 'author': author,
    if (description != null) 'description': description,
    if (yield != null) 'yield': yield,
    if (totalTime != null) 'totalMinutes': totalTime!.inMinutes,
    if (prepTime != null) 'prepMinutes': prepTime!.inMinutes,
    if (cookTime != null) 'cookMinutes': cookTime!.inMinutes,
    'ingredients': ingredients,
    'stepGroups': [for (final g in stepGroups) g.toJson()],
    if (imageUrl != null) 'imageUrl': imageUrl,
    if (imagePath != null) 'imagePath': imagePath,
    'savedAt': savedAt.toIso8601String(),
    if (folders.isNotEmpty) 'folders': folders,
  };

  factory Recipe.fromJson(Map<String, dynamic> json) {
    Duration? minutes(String key) {
      final v = json[key];
      return v is int ? Duration(minutes: v) : null;
    }

    return Recipe(
      id: json['id'] as String,
      sourceUrl: json['sourceUrl'] as String?,
      title: json['title'] as String,
      author: json['author'] as String?,
      description: json['description'] as String?,
      yield: json['yield'] as String?,
      totalTime: minutes('totalMinutes'),
      prepTime: minutes('prepMinutes'),
      cookTime: minutes('cookMinutes'),
      ingredients: List<String>.from(json['ingredients'] as List),
      stepGroups: [
        for (final g in json['stepGroups'] as List)
          StepGroup.fromJson(g as Map<String, dynamic>),
      ],
      imageUrl: json['imageUrl'] as String?,
      imagePath: json['imagePath'] as String?,
      savedAt: DateTime.parse(json['savedAt'] as String),
      folders: List<String>.from(json['folders'] as List? ?? const []),
    );
  }
}

/// "1 hr 15 min", "45 min".
String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  if (h == 0) return '$m min';
  if (m == 0) return '$h hr';
  return '$h hr $m min';
}
