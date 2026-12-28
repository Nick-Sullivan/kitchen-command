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

/// Something you noted about the recipe on a given day: what you changed
/// and how it went.
class RecipeNote {
  const RecipeNote({required this.date, required this.text});

  final DateTime date;
  final String text;

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'text': text,
  };

  factory RecipeNote.fromJson(Map<String, dynamic> json) => RecipeNote(
    date: DateTime.parse(json['date'] as String),
    text: json['text'] as String,
  );
}

/// Another saved recipe that goes with this one.
class RecipeSide {
  const RecipeSide(this.id, {this.picked = true});

  final String id;

  /// Whether it was wanted last time.
  final bool picked;

  Map<String, dynamic> toJson() => {'id': id, 'picked': picked};

  factory RecipeSide.fromJson(Map<String, dynamic> json) =>
      RecipeSide(json['id'] as String, picked: json['picked'] as bool);
}

/// Where you put a step in a combined cook.
class StepPlace {
  const StepPlace({required this.id, required this.step, required this.left});

  /// The recipe it's from.
  final String id;

  /// Its text, so rewording a step drops its old place.
  final String step;

  /// How long before everything's ready.
  final Duration left;

  Map<String, dynamic> toJson() => {
    'id': id,
    'step': step,
    'left': left.inSeconds,
  };

  factory StepPlace.fromJson(Map<String, dynamic> json) => StepPlace(
    id: json['id'] as String,
    step: json['step'] as String,
    left: Duration(seconds: json['left'] as int),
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
    this.notes = const [],
    this.sides = const [],
    this.stepOrder = const [],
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

  /// Your notes, newest first.
  final List<RecipeNote> notes;

  /// In the order they were added. One may since have been deleted.
  final List<RecipeSide> sides;

  /// The order you put its steps and its sides' in; empty if you haven't.
  final List<StepPlace> stepOrder;

  List<String> get allSteps => [for (final g in stepGroups) ...g.steps];

  bool get isComplete => ingredients.isNotEmpty && allSteps.isNotEmpty;

  Recipe copyWith({
    String? id,
    String? imagePath,
    DateTime? savedAt,
    List<String>? folders,
    List<RecipeNote>? notes,
    List<RecipeSide>? sides,
    List<StepPlace>? stepOrder,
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
    notes: notes ?? this.notes,
    sides: sides ?? this.sides,
    stepOrder: stepOrder ?? this.stepOrder,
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
    if (notes.isNotEmpty) 'notes': [for (final n in notes) n.toJson()],
    if (sides.isNotEmpty) 'sides': [for (final s in sides) s.toJson()],
    if (stepOrder.isNotEmpty)
      'stepOrder': [for (final s in stepOrder) s.toJson()],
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
      notes: [
        for (final n in json['notes'] as List? ?? const [])
          RecipeNote.fromJson(n as Map<String, dynamic>),
      ],
      sides: [
        for (final s in json['sides'] as List? ?? const [])
          RecipeSide.fromJson(s as Map<String, dynamic>),
      ],
      stepOrder: [
        for (final s in json['stepOrder'] as List? ?? const [])
          StepPlace.fromJson(s as Map<String, dynamic>),
      ],
    );
  }
}

/// "13 Dec 2026".
String formatDate(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

/// "1 hr 15 min", "45 min", "30 sec".
String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = d.inSeconds % 60;
  return [
    if (h > 0) '$h hr',
    if (m > 0 || (h == 0 && s == 0)) '$m min',
    if (s > 0) '$s sec',
  ].join(' ');
}
