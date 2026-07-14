import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:real_page_flip/real_page_flip.dart';

void main() {
  runApp(const PlanifMiamApp());
}

enum AppSection { home, cookbook, book, planner, shopping, add, profile }

enum AppLanguage { en, fr, ar }

enum MealFilter { all, breakfast, lunch, dinner, dessert, snack }

enum DietFilter { all, vegetarian, vegan, glutenFree, dairyFree, highProtein }

enum PlanStatus { recipe, skip, takeout }

class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.mealType,
    required this.portions,
    required this.prepTime,
    required this.cookTime,
    required this.tags,
    required this.ingredients,
    required this.instructions,
  });

  final String id;
  final String title;
  final String mealType;
  final String portions;
  final String prepTime;
  final String cookTime;
  final List<String> tags;
  final List<String> ingredients;
  final List<String> instructions;

  factory Recipe.fromJson(Map<String, dynamic> json) {
    return Recipe(
      id: json['id'] as String,
      title: json['title'] as String,
      mealType: json['mealType'] as String,
      portions: json['portions'] as String,
      prepTime: json['prepTime'] as String,
      cookTime: json['cookTime'] as String,
      tags: List<String>.from(json['tags'] as List<dynamic>),
      ingredients: List<String>.from(json['ingredients'] as List<dynamic>),
      instructions: List<String>.from(json['instructions'] as List<dynamic>),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'mealType': mealType,
        'portions': portions,
        'prepTime': prepTime,
        'cookTime': cookTime,
        'tags': tags,
        'ingredients': ingredients,
        'instructions': instructions,
      };
}

class PlannedMeal {
  const PlannedMeal({required this.status, this.recipeId});

  final PlanStatus status;
  final String? recipeId;

  factory PlannedMeal.fromJson(Map<String, dynamic> json) {
    return PlannedMeal(
      status: PlanStatus.values[(json['status'] as num).toInt()],
      recipeId: json['recipeId'] as String?,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'status': status.index,
        'recipeId': recipeId,
      };
}

class ParsedIngredient {
  const ParsedIngredient({required this.name, required this.amount, required this.unit});

  final String name;
  final double amount;
  final String unit;

  String get key => '${unit.trim().toLowerCase()}|${name.trim().toLowerCase()}';

  String get display {
    final String amountText = amount == amount.roundToDouble() ? amount.toInt().toString() : amount.toStringAsFixed(1);
    return unit.isEmpty ? '$amountText $name' : '$amountText$unit $name';
  }
}

class ShoppingItem {
  ShoppingItem({required this.name, required this.unit, required this.amount});

  final String name;
  final String unit;
  double amount;

  String get key => '${unit.trim().toLowerCase()}|${name.trim().toLowerCase()}';

  String get display {
    final String amountText = amount == amount.roundToDouble() ? amount.toInt().toString() : amount.toStringAsFixed(1);
    return unit.isEmpty ? '$amountText $name' : '$amountText$unit $name';
  }
}

const List<String> _days = <String>['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const List<String> _slots = <String>['Breakfast', 'Lunch', 'Dinner', 'Snack'];

final List<Recipe> _seedRecipes = <Recipe>[
  Recipe(
    id: 'chicken-tagine',
    title: 'Chicken Tagine',
    mealType: 'Dinner',
    portions: '4 people',
    prepTime: '20 min',
    cookTime: '45 min',
    tags: <String>['High Protein', 'Dairy-Free'],
    ingredients: <String>['800g chicken', '2 onions', '3 carrots', '1 tsp ginger', 'olive oil'],
    instructions: <String>['Brown the chicken.', 'Add vegetables and spices.', 'Simmer until tender.'],
  ),
  Recipe(
    id: 'quiche-lorraine',
    title: 'Quiche Lorraine',
    mealType: 'Lunch',
    portions: '6 people',
    prepTime: '15 min',
    cookTime: '35 min',
    tags: <String>['Vegetarian'],
    ingredients: <String>['1 pastry crust', '3 eggs', '200ml cream', '100g cheese'],
    instructions: <String>['Mix the filling.', 'Pour into crust.', 'Bake until golden.'],
  ),
  Recipe(
    id: 'tiramisu',
    title: 'Tiramisu',
    mealType: 'Dessert',
    portions: '8 people',
    prepTime: '25 min',
    cookTime: '0 min',
    tags: <String>['Vegetarian'],
    ingredients: <String>['250g mascarpone', 'coffee', 'ladyfingers', 'cocoa powder'],
    instructions: <String>['Prepare coffee.', 'Layer cream and biscuits.', 'Chill before serving.'],
  ),
  Recipe(
    id: 'zucchini-pancakes',
    title: 'Zucchini Pancakes',
    mealType: 'Breakfast',
    portions: '2 people',
    prepTime: '10 min',
    cookTime: '15 min',
    tags: <String>['Vegetarian'],
    ingredients: <String>['2 zucchini', '2 eggs', '50g cheese', '1 onion'],
    instructions: <String>['Grate vegetables.', 'Mix everything.', 'Pan-fry until crisp.'],
  ),
];

final Map<String, PlannedMeal> _seedPlan = <String, PlannedMeal>{
  'Monday|Dinner': const PlannedMeal(status: PlanStatus.recipe, recipeId: 'chicken-tagine'),
  'Tuesday|Dinner': const PlannedMeal(status: PlanStatus.recipe, recipeId: 'quiche-lorraine'),
  'Friday|Dessert': const PlannedMeal(status: PlanStatus.recipe, recipeId: 'tiramisu'),
  'Wednesday|Lunch': const PlannedMeal(status: PlanStatus.skip),
};

class _BookPageData {
  const _BookPageData({required this.recipeTitle, required this.pageNumber, required this.totalPages, required this.content});
  final String recipeTitle;
  final int pageNumber;
  final int totalPages;
  final Widget content;
}

List<_BookPageData> _buildRecipePages(List<Recipe> recipes, ThemeMode themeMode) {
  final List<_BookPageData> pages = <_BookPageData>[];
  final bool dark = themeMode == ThemeMode.dark;
  final Color bgColor = dark ? const Color(0xFF111D2A) : const Color(0xFFF4F4F9);
  final Color textColor = const Color(0xFF5D6D7E);
  final Color accentColor = const Color(0xFFFDE74C);
  final Color lavender = const Color(0xFFC3B1E1);

  for (final Recipe recipe in recipes) {
    final List<_BookPageData> recipePages = <_BookPageData>[];

    recipePages.add(_BookPageData(
      recipeTitle: recipe.title,
      pageNumber: 0,
      totalPages: 0,
      content: _BookOverviewPage(recipe: recipe, bgColor: bgColor, textColor: textColor, accentColor: accentColor, lavender: lavender),
    ));

    if (recipe.ingredients.length >= 4) {
      recipePages.add(_BookPageData(
        recipeTitle: recipe.title,
        pageNumber: 0,
        totalPages: 0,
        content: _BookIngredientsPage(recipe: recipe, bgColor: bgColor, textColor: textColor, lavender: lavender),
      ));
    }

    if (recipe.instructions.length >= 2) {
      recipePages.add(_BookPageData(
        recipeTitle: recipe.title,
        pageNumber: 0,
        totalPages: 0,
        content: _BookInstructionsPage(recipe: recipe, bgColor: bgColor, textColor: textColor, lavender: lavender),
      ));
    }

    final int total = recipePages.length;
    for (int i = 0; i < recipePages.length; i++) {
      recipePages[i] = _BookPageData(
        recipeTitle: recipePages[i].recipeTitle,
        pageNumber: i + 1,
        totalPages: total,
        content: recipePages[i].content,
      );
    }

    pages.addAll(recipePages);
  }

  return pages;
}

class PlanifMiamApp extends StatefulWidget {
  const PlanifMiamApp({super.key});

  @override
  State<PlanifMiamApp> createState() => _PlanifMiamAppState();
}

class _PlanifMiamAppState extends State<PlanifMiamApp> {
  static const Color _lavender = Color(0xFFC3B1E1);
  static const Color _accent = Color(0xFFFDE74C);
  static const Color _milk = Color(0xFFF4F4F9);

  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _pantryController = TextEditingController(text: '3 eggs, milk, zucchini');
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _portionsController = TextEditingController(text: '4 people');
  final TextEditingController _prepController = TextEditingController(text: '20 min');
  final TextEditingController _cookController = TextEditingController(text: '30 min');
  final TextEditingController _tagsController = TextEditingController(text: 'Vegetarian, High Protein');
  final TextEditingController _ingredientsController = TextEditingController(text: '200g flour\n2 eggs\n1 tsp baking soda');
  final TextEditingController _instructionsController = TextEditingController(text: '1. Mix ingredients\n2. Bake\n3. Serve');

  ThemeMode _themeMode = ThemeMode.dark;
  AppLanguage _language = AppLanguage.en;
  AppSection _section = AppSection.home;
  MealFilter _mealFilter = MealFilter.all;
  DietFilter _dietFilter = DietFilter.all;
  bool _loading = true;

  List<Recipe> _recipes = List<Recipe>.of(_seedRecipes);
  Map<String, PlannedMeal> _plan = Map<String, PlannedMeal>.of(_seedPlan);
  Set<String> _ownedShoppingKeys = <String>{};

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _pantryController.dispose();
    _titleController.dispose();
    _portionsController.dispose();
    _prepController.dispose();
    _cookController.dispose();
    _tagsController.dispose();
    _ingredientsController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  Future<void> _loadState() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String>? recipeJson = prefs.getStringList('recipes');
    final String? planJson = prefs.getString('plan');
    final List<String>? ownedKeys = prefs.getStringList('ownedShoppingKeys');

    if (recipeJson != null && recipeJson.isNotEmpty) {
      _recipes = recipeJson.map((String item) => Recipe.fromJson(jsonDecode(item) as Map<String, dynamic>)).toList(growable: true);
    }

    if (planJson != null && planJson.isNotEmpty) {
      final Map<String, dynamic> decoded = jsonDecode(planJson) as Map<String, dynamic>;
      _plan = decoded.map((String key, dynamic value) => MapEntry(key, PlannedMeal.fromJson(value as Map<String, dynamic>)));
    }

    if (ownedKeys != null) {
      _ownedShoppingKeys = ownedKeys.toSet();
    }

    _themeMode = prefs.getString('themeMode') == 'light' ? ThemeMode.light : ThemeMode.dark;
    _language = AppLanguage.values[prefs.getInt('language') ?? 0];

    if (_ownedShoppingKeys.isEmpty) {
      final List<ShoppingItem> defaultList = _buildShoppingList(includeOwnedItems: true);
      if (defaultList.isNotEmpty) {
        _ownedShoppingKeys = <String>{defaultList.first.key};
      }
    }

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _persistState() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('recipes', _recipes.map((Recipe recipe) => jsonEncode(recipe.toJson())).toList(growable: false));
    await prefs.setString('plan', jsonEncode(_plan.map((String key, PlannedMeal value) => MapEntry(key, value.toJson()))));
    await prefs.setString('themeMode', _themeMode == ThemeMode.light ? 'light' : 'dark');
    await prefs.setInt('language', _language.index);
    await prefs.setStringList('ownedShoppingKeys', _ownedShoppingKeys.toList(growable: false));
  }

  String t(String en, String fr, String ar) {
    switch (_language) {
      case AppLanguage.en:
        return en;
      case AppLanguage.fr:
        return fr;
      case AppLanguage.ar:
        return ar;
    }
  }

  String _planKey(String day, String slot) => '$day|$slot';

  Recipe? _recipeById(String? id) {
    if (id == null) return null;
    for (final Recipe recipe in _recipes) {
      if (recipe.id == id) return recipe;
    }
    return null;
  }

  PlannedMeal _planFor(String day, String slot) => _plan[_planKey(day, slot)] ?? const PlannedMeal(status: PlanStatus.takeout);

  List<Recipe> get _filteredRecipes {
    final String query = _searchController.text.trim().toLowerCase();
    return _recipes.where((Recipe recipe) {
      final bool nameMatch = query.isEmpty || recipe.title.toLowerCase().contains(query);
      final bool ingredientMatch = query.isEmpty || recipe.ingredients.join(' ').toLowerCase().contains(query);
      final bool mealMatch = _mealFilter == MealFilter.all || recipe.mealType.toLowerCase() == _mealFilter.name;
      final bool dietMatch = _dietFilter == DietFilter.all || recipe.tags.map((String tag) => tag.toLowerCase()).contains(_dietFilter.name.toLowerCase());
      return (nameMatch || ingredientMatch) && mealMatch && dietMatch;
    }).toList(growable: false);
  }

  List<Recipe> _pantryMatches(String pantryInput) {
    final Set<String> terms = pantryInput
        .toLowerCase()
        .split(RegExp(r'[,;\n]'))
        .map((String part) => part.trim())
        .where((String part) => part.isNotEmpty)
        .toSet();

    final List<Recipe> matches = <Recipe>[];
    for (final Recipe recipe in _recipes) {
      final Set<String> ingredientTokens = recipe.ingredients
          .map((String value) => value.toLowerCase())
          .expand((String value) => value.split(RegExp(r'\s+')))
          .toSet();
      final int hitCount = terms.where((String term) => ingredientTokens.any((String token) => token.contains(term) || term.contains(token))).length;
      if (hitCount > 0) matches.add(recipe);
    }
    matches.sort((Recipe a, Recipe b) => b.ingredients.length.compareTo(a.ingredients.length));
    return matches;
  }

  ParsedIngredient _parseIngredient(String raw) {
    final String input = raw.trim();
    final RegExp exp = RegExp(r'^([0-9]+(?:[\.,][0-9]+)?)\s*([a-zA-Zµ]+)?\s*(.*)$');
    final Match? match = exp.firstMatch(input);
    if (match != null && (match.group(3) ?? '').trim().isNotEmpty) {
      final double amount = double.parse(match.group(1)!.replaceAll(',', '.'));
      final String unit = (match.group(2) ?? '').trim();
      final String name = (match.group(3) ?? '').trim();
      return ParsedIngredient(name: name, amount: amount, unit: unit);
    }
    return ParsedIngredient(name: input, amount: 1, unit: '');
  }

  List<ShoppingItem> _buildShoppingList({bool includeOwnedItems = false}) {
    final Map<String, ShoppingItem> merged = <String, ShoppingItem>{};
    for (final PlannedMeal meal in _plan.values) {
      if (meal.status != PlanStatus.recipe) continue;
      final Recipe? recipe = _recipeById(meal.recipeId);
      if (recipe == null) continue;
      for (final String ingredient in recipe.ingredients) {
        final ParsedIngredient parsed = _parseIngredient(ingredient);
        final ShoppingItem item = merged.putIfAbsent(parsed.key, () => ShoppingItem(name: parsed.name, unit: parsed.unit, amount: 0));
        item.amount += parsed.amount;
      }
    }
    final List<ShoppingItem> items = merged.values.toList(growable: false)..sort((ShoppingItem a, ShoppingItem b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (includeOwnedItems) return items;
    return items.where((ShoppingItem item) => !_ownedShoppingKeys.contains(item.key)).toList(growable: false);
  }

  void _toggleTheme() {
    setState(() => _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
    _persistState();
  }

  void _setLanguage(AppLanguage language) {
    setState(() => _language = language);
    _persistState();
  }

  void _updatePlan(String day, String slot, String value) {
    setState(() {
      if (value == 'skip') {
        _plan[_planKey(day, slot)] = const PlannedMeal(status: PlanStatus.skip);
      } else if (value == 'takeout') {
        _plan[_planKey(day, slot)] = const PlannedMeal(status: PlanStatus.takeout);
      } else {
        _plan[_planKey(day, slot)] = PlannedMeal(status: PlanStatus.recipe, recipeId: value);
      }
    });
    _persistState();
  }

  void _toggleOwned(ShoppingItem item) {
    setState(() {
      if (_ownedShoppingKeys.contains(item.key)) {
        _ownedShoppingKeys.remove(item.key);
      } else {
        _ownedShoppingKeys.add(item.key);
      }
    });
    _persistState();
  }

  void _saveRecipe() {
    if (_titleController.text.trim().isEmpty) {
      _showSnack(t('Add a recipe title first.', 'Ajoutez un titre de recette.', 'أضف عنوانًا للوصفة أولًا.'));
      return;
    }

    final String id = _titleController.text.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    final String selectedMealType = _mealFilter == MealFilter.all ? 'Dinner' : _mealFilter.name;
    final Recipe recipe = Recipe(
      id: id,
      title: _titleController.text.trim(),
      mealType: selectedMealType,
      portions: _portionsController.text.trim().isEmpty ? '4 people' : _portionsController.text.trim(),
      prepTime: _prepController.text.trim().isEmpty ? '20 min' : _prepController.text.trim(),
      cookTime: _cookController.text.trim().isEmpty ? '30 min' : _cookController.text.trim(),
      tags: _tagsController.text.split(',').map((String tag) => tag.trim()).where((String tag) => tag.isNotEmpty).toList(growable: false),
      ingredients: _ingredientsController.text.split(RegExp(r'\n+')).map((String ingredient) => ingredient.trim()).where((String ingredient) => ingredient.isNotEmpty).toList(growable: false),
      instructions: _instructionsController.text.split(RegExp(r'\n+')).map((String instruction) => instruction.trim()).where((String instruction) => instruction.isNotEmpty).toList(growable: false),
    );

    setState(() {
      _recipes = <Recipe>[recipe, ..._recipes.where((Recipe item) => item.id != recipe.id)];
      _section = AppSection.cookbook;
      _searchController.clear();
      _mealFilter = MealFilter.all;
      _dietFilter = DietFilter.all;
    });
    _persistState();

    _titleController.clear();
    _portionsController.text = '4 people';
    _prepController.text = '20 min';
    _cookController.text = '30 min';
    _tagsController.text = 'Vegetarian, High Protein';
    _ingredientsController.text = '200g flour\n2 eggs\n1 tsp baking soda';
    _instructionsController.text = '1. Mix ingredients\n2. Bake\n3. Serve';

    _showSnack(t('Recipe saved locally.', 'Recette enregistrée localement.', 'تم حفظ الوصفة محليًا.'));
  }

  void _copyShoppingList() {
    Clipboard.setData(ClipboardData(text: _buildShoppingList().map((ShoppingItem item) => item.display).join('\n')));
    _showSnack(t('Shopping list copied.', 'Liste de courses copiée.', 'تم نسخ قائمة التسوق.'));
  }

  void _showPrintPreview() {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        final List<ShoppingItem> items = _buildShoppingList();
        return AlertDialog(
          title: Text(t('Print Preview', 'Aperçu avant impression', 'معاينة الطباعة')),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(t('Checklist style, large font.', 'Style checklist, gros texte.', 'نمط قائمة مرجعية وخط كبير.')),
                  const SizedBox(height: 12),
                  for (final ShoppingItem item in items) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('☐ ${item.display}', style: const TextStyle(fontSize: 16))),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Close', 'Fermer', 'إغلاق'))),
          ],
        );
      },
    );
  }

  void _showMagicSheet(BuildContext sheetContext) {
    showModalBottomSheet<void>(
      context: sheetContext,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext context) {
        String localQuery = _pantryController.text;
        return StatefulBuilder(
          builder: (BuildContext context, void Function(void Function()) setModalState) {
            final List<Recipe> matches = _pantryMatches(localQuery);
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(t('What can I cook?', 'Que puis-je cuisiner ?', 'ماذا أستطيع أن أطبخ؟'), style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _pantryController,
                    decoration: InputDecoration(
                      hintText: t('3 eggs, milk, zucchini', '3 œufs, lait, courgette', '3 بيضات، حليب، كوسا'),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onChanged: (String value) {
                      setModalState(() => localQuery = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(matches.isEmpty ? t('No direct matches yet.', 'Aucun résultat direct pour le moment.', 'لا توجد نتائج مباشرة حتى الآن.') : t('Suggestions', 'Suggestions', 'اقتراحات'), style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: matches.isEmpty
                        ? <Widget>[Chip(label: Text(t('Try adding more ingredients', 'Ajoutez plus d’ingrédients', 'جرّب إضافة المزيد من المكونات')))]
                        : matches.take(4).map((Recipe recipe) => ActionChip(
                              label: Text(recipe.title),
                              onPressed: () {
                                Navigator.pop(context);
                                setState(() {
                                  _section = AppSection.cookbook;
                                  _searchController.text = recipe.title;
                                  _mealFilter = MealFilter.all;
                                  _dietFilter = DietFilter.all;
                                });
                              },
                            )).toList(growable: false),
                  ),
                  const SizedBox(height: 12),
                  Text(t('Pick a recipe and the planner or shopping list will guide you from there.', 'Choisissez une recette et le planning ou la liste de courses vous guideront ensuite.', 'اختر وصفة وسيقودك المخطط أو قائمة التسوق بعد ذلك.')), 
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  List<Widget> _navDestinations() {
    return <Widget>[
      NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: t('Home', 'Accueil', 'الرئيسية')),
      NavigationDestination(icon: const Icon(Icons.menu_book_outlined), selectedIcon: const Icon(Icons.menu_book), label: t('Cookbook', 'Recettes', 'الوصفات')),
      NavigationDestination(icon: const Icon(Icons.auto_stories_outlined), selectedIcon: const Icon(Icons.auto_stories), label: t('Book', 'Livre', 'الكتاب')),
      NavigationDestination(icon: const Icon(Icons.calendar_month_outlined), selectedIcon: const Icon(Icons.calendar_month), label: t('Planner', 'Planning', 'المخطط')),
      NavigationDestination(icon: const Icon(Icons.shopping_cart_outlined), selectedIcon: const Icon(Icons.shopping_cart), label: t('Shopping', 'Courses', 'التسوق')),
      NavigationDestination(icon: const Icon(Icons.add_circle_outline), selectedIcon: const Icon(Icons.add_circle), label: t('Add New', 'Ajouter', 'إضافة')),
      NavigationDestination(icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: t('Profile', 'Profil', 'الملف')),
    ];
  }

  Widget _sectionBody(BuildContext context) {
    switch (_section) {
      case AppSection.home:
        return _HomePage(themeMode: _themeMode, onRecipeAction: () => _showMagicSheet(context));
      case AppSection.cookbook:
        return _CookbookPage(
          themeMode: _themeMode,
          recipes: _filteredRecipes,
          searchController: _searchController,
          mealFilter: _mealFilter,
          dietFilter: _dietFilter,
          onMealFilterChanged: (MealFilter value) => setState(() => _mealFilter = value),
          onDietFilterChanged: (DietFilter value) => setState(() => _dietFilter = value),
          onSearchChanged: (_) => setState(() {}),
          onRecipeTap: (Recipe recipe) {
            _searchController.text = recipe.title;
            setState(() => _section = AppSection.home);
          },
          t: t,
        );
      case AppSection.book:
        return RecipeFlipbookView(recipes: _recipes, themeMode: _themeMode);
      case AppSection.planner:
        return _PlannerPage(
          themeMode: _themeMode,
          recipes: _recipes,
          planFor: _planFor,
          updatePlan: _updatePlan,
          t: t,
        );
      case AppSection.shopping:
        return _ShoppingPage(
          themeMode: _themeMode,
          shoppingItems: _buildShoppingList(),
          ownedKeys: _ownedShoppingKeys,
          onToggleOwned: _toggleOwned,
          onCopy: _copyShoppingList,
          onPrint: _showPrintPreview,
          t: t,
        );
      case AppSection.add:
        return _AddRecipePage(
          themeMode: _themeMode,
          titleController: _titleController,
          portionsController: _portionsController,
          prepController: _prepController,
          cookController: _cookController,
          tagsController: _tagsController,
          ingredientsController: _ingredientsController,
          instructionsController: _instructionsController,
          onSave: _saveRecipe,
          t: t,
        );
      case AppSection.profile:
        return _ProfilePage(
          themeMode: _themeMode,
          language: _language,
          onThemeToggle: _toggleTheme,
          onLanguageChanged: _setLanguage,
          t: t,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: _themeMode == ThemeMode.dark ? const Color(0xFF09131D) : _milk,
          body: const Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final ThemeData lightTheme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: _lavender, brightness: Brightness.light).copyWith(
        primary: _lavender,
        secondary: _accent,
        surface: Colors.white,
        onSurface: const Color(0xFF344155),
      ),
      scaffoldBackgroundColor: _milk,
      appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: _lavender.withValues(alpha: 0.3))),
      ),
    );

    final ThemeData darkTheme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: _lavender, brightness: Brightness.dark).copyWith(
        primary: _lavender,
        secondary: _accent,
        surface: const Color(0xFF111D2A),
        onSurface: const Color(0xFFF3F6FB),
      ),
      scaffoldBackgroundColor: const Color(0xFF09131D),
      appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0),
      cardTheme: CardThemeData(
        color: const Color(0xFF111D2A),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: _lavender.withValues(alpha: 0.14))),
      ),
    );

    final ThemeData theme = _themeMode == ThemeMode.dark ? darkTheme : lightTheme;
    final TextDirection direction = _language == AppLanguage.ar ? TextDirection.rtl : TextDirection.ltr;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Planif\'Miam',
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: _themeMode,
      locale: switch (_language) {
        AppLanguage.en => const Locale('en'),
        AppLanguage.fr => const Locale('fr'),
        AppLanguage.ar => const Locale('ar'),
      },
      builder: (BuildContext context, Widget? child) => Directionality(textDirection: direction, child: child ?? const SizedBox.shrink()),
      home: Scaffold(
        appBar: AppBar(
          title: Row(
            children: <Widget>[
              CircleAvatar(
                radius: 18,
                backgroundColor: theme.colorScheme.primary,
                child: Text('P', style: TextStyle(color: theme.colorScheme.onSurface, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
              Text("Planif'Miam", style: TextStyle(fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface)),
            ],
          ),
          actions: <Widget>[
            IconButton(onPressed: _toggleTheme, icon: Icon(_themeMode == ThemeMode.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined)),
            PopupMenuButton<AppLanguage>(
              icon: const Icon(Icons.language_outlined),
              onSelected: _setLanguage,
              itemBuilder: (BuildContext context) => <PopupMenuEntry<AppLanguage>>[
                const PopupMenuItem<AppLanguage>(value: AppLanguage.en, child: Text('English')),
                const PopupMenuItem<AppLanguage>(value: AppLanguage.fr, child: Text('Français')),
                const PopupMenuItem<AppLanguage>(value: AppLanguage.ar, child: Text('العربية')),
              ],
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Builder(builder: (BuildContext context) => _sectionBody(context)),
        floatingActionButton: Builder(
          builder: (BuildContext context) {
            return FloatingActionButton.extended(
              onPressed: () => _showMagicSheet(context),
              backgroundColor: _accent,
              foregroundColor: theme.colorScheme.onSurface,
              icon: const Icon(Icons.auto_awesome),
              label: Text(t('What can I cook?', 'Que puis-je cuisiner ?', 'ماذا أستطيع أن أطبخ؟')),
            );
          },
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _section.index,
          onDestinationSelected: (int index) => setState(() => _section = AppSection.values[index]),
          destinations: _navDestinations(),
        ),
      ),
    );
  }
}

class _HomePage extends StatelessWidget {
  const _HomePage({required this.themeMode, required this.onRecipeAction});

  final ThemeMode themeMode;
  final VoidCallback onRecipeAction;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool dark = themeMode == ThemeMode.dark;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        Text(dark ? 'Good evening, chef.' : 'Good morning, chef.', style: theme.textTheme.headlineLarge),
        const SizedBox(height: 6),
        Text('Your cookbook, weekly planner, and grocery list are ready offline.', style: theme.textTheme.bodyLarge),
        const SizedBox(height: 16),
        _SectionHeader(title: 'Recipe of the Day', action: 'Open magic', onTap: onRecipeAction),
        const SizedBox(height: 12),
        _RecipeFeatureCard(recipe: _seedRecipes.first),
        const SizedBox(height: 16),
        const _SectionHeader(title: 'Current Menu Plan', action: 'View planner'),
        const SizedBox(height: 12),
        for (final MapEntry<String, PlannedMeal> entry in _seedPlan.entries)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: _PlannerPreviewRow(dayAndSlot: entry.key, plannedMeal: entry.value)),
      ],
    );
  }
}

class _CookbookPage extends StatelessWidget {
  const _CookbookPage({
    required this.themeMode,
    required this.recipes,
    required this.searchController,
    required this.mealFilter,
    required this.dietFilter,
    required this.onMealFilterChanged,
    required this.onDietFilterChanged,
    required this.onSearchChanged,
    required this.onRecipeTap,
    required this.t,
  });

  final ThemeMode themeMode;
  final List<Recipe> recipes;
  final TextEditingController searchController;
  final MealFilter mealFilter;
  final DietFilter dietFilter;
  final ValueChanged<MealFilter> onMealFilterChanged;
  final ValueChanged<DietFilter> onDietFilterChanged;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<Recipe> onRecipeTap;
  final String Function(String, String, String) t;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool dark = themeMode == ThemeMode.dark;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        Text(t('Cookbook', 'Recettes', 'الوصفات'), style: theme.textTheme.headlineLarge),
        const SizedBox(height: 8),
        Text(t('Search by name, ingredient, diet, or meal type.', 'Recherche par nom, ingrédient, régime ou type de repas.', 'ابحث بالاسم أو المكون أو النظام الغذائي أو نوع الوجبة.'), style: theme.textTheme.bodyLarge),
        const SizedBox(height: 16),
        TextField(
          controller: searchController,
          onChanged: onSearchChanged,
          decoration: InputDecoration(
            hintText: t('Recipes, ingredients, cuisines...', 'Recettes, ingrédients, cuisines...', 'الوصفات، المكونات، المطابخ...'),
            prefixIcon: const Icon(Icons.search),
            filled: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: MealFilter.values.map((MealFilter filter) {
            return FilterChip(
              selected: mealFilter == filter,
              label: Text(filter == MealFilter.all ? t('All', 'Tout', 'الكل') : filter.name.toUpperCase()),
              onSelected: (_) => onMealFilterChanged(filter),
            );
          }).toList(growable: false),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: DietFilter.values.map((DietFilter filter) {
            final String label = switch (filter) {
              DietFilter.all => t('All diets', 'Tous les régimes', 'كل الأنظمة'),
              DietFilter.vegetarian => t('Vegetarian', 'Végétarien', 'نباتي'),
              DietFilter.vegan => t('Vegan', 'Végétalien', 'فيغن'),
              DietFilter.glutenFree => t('Gluten-Free', 'Sans gluten', 'خالي من الغلوتين'),
              DietFilter.dairyFree => t('Dairy-Free', 'Sans lait', 'خالي من الألبان'),
              DietFilter.highProtein => t('High Protein', 'Riche en protéines', 'عالي البروتين'),
            };
            return FilterChip(
              selected: dietFilter == filter,
              label: Text(label),
              onSelected: (_) => onDietFilterChanged(filter),
            );
          }).toList(growable: false),
        ),
        const SizedBox(height: 16),
        Text('${recipes.length} ${t('recipe(s) found', 'recette(s) trouvée(s)', 'وصفة/وصفات تم العثور عليها')}', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        for (final Recipe recipe in recipes)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _RecipeCard(recipe: recipe, onTap: () => onRecipeTap(recipe), highlight: dark),
          ),
      ],
    );
  }
}

class _PlannerPage extends StatelessWidget {
  const _PlannerPage({required this.themeMode, required this.recipes, required this.planFor, required this.updatePlan, required this.t});

  final ThemeMode themeMode;
  final List<Recipe> recipes;
  final PlannedMeal Function(String day, String slot) planFor;
  final void Function(String day, String slot, String value) updatePlan;
  final String Function(String, String, String) t;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final List<DropdownMenuItem<String>> options = <DropdownMenuItem<String>>[
      DropdownMenuItem<String>(value: 'takeout', child: Text(t('Takeout', 'À emporter', 'طلب خارجي'))),
      DropdownMenuItem<String>(value: 'skip', child: Text(t('Skip', 'Sauter', 'تخطي'))),
      ...recipes.map((Recipe recipe) => DropdownMenuItem<String>(value: recipe.id, child: Text(recipe.title))),
    ];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        Text(t('Weekly Planner', 'Planning hebdomadaire', 'المخطط الأسبوعي'), style: theme.textTheme.headlineLarge),
        const SizedBox(height: 8),
        Text(t('Plan breakfast, lunch, dinner, and snacks for the week.', 'Planifiez le petit-déjeuner, le déjeuner, le dîner et les collations.', 'خطط للفطور والغداء والعشاء والوجبات الخفيفة للأسبوع.'), style: theme.textTheme.bodyLarge),
        const SizedBox(height: 16),
        for (final String day in _days)
          _PlannerDayCard(
            day: day,
            slots: _slots,
            valueFor: (String slot) => planFor(day, slot),
            options: options,
            onChanged: (String slot, String value) => updatePlan(day, slot, value),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('Shopping list updated.', 'Liste de courses mise à jour.', 'تم تحديث قائمة التسوق.')))),
          icon: const Icon(Icons.shopping_cart_checkout),
          label: Text(t('Generate Grocery List', 'Générer la liste de courses', 'إنشاء قائمة التسوق')),
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
        ),
      ],
    );
  }
}

class _AddRecipePage extends StatelessWidget {
  const _AddRecipePage({
    required this.themeMode,
    required this.titleController,
    required this.portionsController,
    required this.prepController,
    required this.cookController,
    required this.tagsController,
    required this.ingredientsController,
    required this.instructionsController,
    required this.onSave,
    required this.t,
  });

  final ThemeMode themeMode;
  final TextEditingController titleController;
  final TextEditingController portionsController;
  final TextEditingController prepController;
  final TextEditingController cookController;
  final TextEditingController tagsController;
  final TextEditingController ingredientsController;
  final TextEditingController instructionsController;
  final VoidCallback onSave;
  final String Function(String, String, String) t;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        Text(t('Add New Recipe', 'Ajouter une recette', 'إضافة وصفة جديدة'), style: theme.textTheme.headlineLarge),
        const SizedBox(height: 8),
        Text(t('Manual entry saves locally and ingredients are parsed automatically.', 'La saisie manuelle est enregistrée localement et les ingrédients sont analysés automatiquement.', 'الإدخال اليدوي يُحفظ محليًا ويتم تحليل المكونات تلقائيًا.'), style: theme.textTheme.bodyLarge),
        const SizedBox(height: 12),
        _FieldCard(title: t('Recipe Title', 'Titre de la recette', 'عنوان الوصفة'), child: TextField(controller: titleController, decoration: InputDecoration(hintText: t('Tiramisu', 'Tiramisu', 'تيراميسو')))),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(child: _FieldCard(title: t('Portions', 'Portions', 'الحصص'), child: TextField(controller: portionsController))),
            const SizedBox(width: 12),
            Expanded(child: _FieldCard(title: t('Prep Time', 'Préparation', 'التحضير'), child: TextField(controller: prepController))),
          ],
        ),
        const SizedBox(height: 12),
        _FieldCard(title: t('Cook Time', 'Cuisson', 'الطهي'), child: TextField(controller: cookController)),
        const SizedBox(height: 12),
        _FieldCard(title: t('Diet Tags', 'Tags alimentaires', 'الوسوم الغذائية'), child: TextField(controller: tagsController, decoration: const InputDecoration(hintText: 'Vegetarian, High Protein'))),
        const SizedBox(height: 12),
        _FieldCard(title: t('Ingredients', 'Ingrédients', 'المكونات'), child: TextField(controller: ingredientsController, maxLines: 5, decoration: const InputDecoration(hintText: '200g flour\n2 eggs\n1 tsp baking soda'))),
        const SizedBox(height: 12),
        _FieldCard(title: t('Instructions', 'Instructions', 'الخطوات'), child: TextField(controller: instructionsController, maxLines: 6, decoration: const InputDecoration(hintText: '1. Mix ingredients\n2. Bake\n3. Serve'))),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: onSave,
          icon: const Icon(Icons.save_outlined),
          label: Text(t('Save Recipe', 'Enregistrer', 'حفظ الوصفة')),
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
        ),
      ],
    );
  }
}

class _ShoppingPage extends StatelessWidget {
  const _ShoppingPage({
    required this.themeMode,
    required this.shoppingItems,
    required this.ownedKeys,
    required this.onToggleOwned,
    required this.onCopy,
    required this.onPrint,
    required this.t,
  });

  final ThemeMode themeMode;
  final List<ShoppingItem> shoppingItems;
  final Set<String> ownedKeys;
  final void Function(ShoppingItem item) onToggleOwned;
  final VoidCallback onCopy;
  final VoidCallback onPrint;
  final String Function(String, String, String) t;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        Text(t('Shopping List', 'Liste de courses', 'قائمة التسوق'), style: theme.textTheme.headlineLarge),
        const SizedBox(height: 8),
        Text(t('Merged from the meal plan and easy to refine with pantry check.', 'Fusionnée à partir du planning et facile à affiner avec la vérification du placard.', 'مجمعة من خطة الوجبات وسهلة التصفية عبر فحص المخزن.'), style: theme.textTheme.bodyLarge),
        const SizedBox(height: 12),
        _InfoCard(
          title: t('Pantry Check', 'Vérification du placard', 'فحص المخزن'),
          subtitle: t('Uncheck items you already have at home and the app removes them from the final list.', 'Décochez les articles déjà à la maison et l’application les retire de la liste finale.', 'أزل علامة العناصر الموجودة لديك وسيحذفها التطبيق من القائمة النهائية.'),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(child: FilledButton.icon(onPressed: onCopy, icon: const Icon(Icons.copy), label: Text(t('Copy', 'Copier', 'نسخ')))),
            const SizedBox(width: 12),
            Expanded(child: FilledButton.tonalIcon(onPressed: onPrint, icon: const Icon(Icons.print_outlined), label: Text(t('Print Preview', 'Aperçu', 'معاينة الطباعة')))),
          ],
        ),
        const SizedBox(height: 16),
        if (shoppingItems.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Text(t('No items yet. Add meals in the planner to generate your list.', 'Aucun article pour le moment. Ajoutez des repas dans le planning pour générer la liste.', 'لا توجد عناصر بعد. أضف وجبات في المخطط لإنشاء القائمة.')),
            ),
          )
        else
          for (final ShoppingItem item in shoppingItems)
            CheckboxListTile(
              value: ownedKeys.contains(item.key),
              onChanged: (_) => onToggleOwned(item),
              title: Text(item.name),
              subtitle: Text(item.display),
            ),
      ],
    );
  }
}

class _ProfilePage extends StatelessWidget {
  const _ProfilePage({required this.themeMode, required this.language, required this.onThemeToggle, required this.onLanguageChanged, required this.t});

  final ThemeMode themeMode;
  final AppLanguage language;
  final VoidCallback onThemeToggle;
  final ValueChanged<AppLanguage> onLanguageChanged;
  final String Function(String, String, String) t;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        Text(t('Profile', 'Profil', 'الملف'), style: theme.textTheme.headlineLarge),
        const SizedBox(height: 8),
        Text(t('Manage theme, language, and offline settings.', 'Gérez le thème, la langue et les paramètres hors ligne.', 'إدارة المظهر واللغة والإعدادات دون اتصال.')),
        const SizedBox(height: 12),
        Card(
          child: SwitchListTile(
            value: themeMode == ThemeMode.dark,
            onChanged: (_) => onThemeToggle(),
            title: Text(t('Dark Theme', 'Thème sombre', 'الوضع الداكن')),
            subtitle: Text(t('Soft light and dark palettes.', 'Palettes douces clair et sombre.', 'ألوان ناعمة فاتحة وداكنة.')),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            title: Text(t('Language', 'Langue', 'اللغة')),
            subtitle: Text(t('English / French / Arabic', 'Anglais / Français / Arabe', 'إنجليزي / فرنسي / عربي')),
            trailing: DropdownButton<AppLanguage>(
              value: language,
              items: const <DropdownMenuItem<AppLanguage>>[
                DropdownMenuItem(value: AppLanguage.en, child: Text('EN')),
                DropdownMenuItem(value: AppLanguage.fr, child: Text('FR')),
                DropdownMenuItem(value: AppLanguage.ar, child: Text('AR')),
              ],
              onChanged: (AppLanguage? value) {
                if (value != null) onLanguageChanged(value);
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            title: Text(t('Offline First', 'Hors ligne d’abord', 'أولوية للعمل دون اتصال')),
            subtitle: Text(t('Recipes and plans are stored on the phone.', 'Les recettes et le planning sont stockés sur le téléphone.', 'تُحفظ الوصفات والخطة على الهاتف.')),
          ),
        ),
      ],
    );
  }
}

class _RecipeFeatureCard extends StatelessWidget {
  const _RecipeFeatureCard({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: Text(recipe.title, style: Theme.of(context).textTheme.titleLarge)),
                Chip(label: Text(recipe.mealType)),
              ],
            ),
            const SizedBox(height: 8),
            Text('${recipe.portions} • ${recipe.prepTime} • ${recipe.cookTime}'),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: recipe.tags.map((String tag) => Chip(label: Text(tag))).toList(growable: false)),
            const SizedBox(height: 10),
            Text(recipe.ingredients.join(' • ')),
          ],
        ),
      ),
    );
  }
}

class _PlannerPreviewRow extends StatelessWidget {
  const _PlannerPreviewRow({required this.dayAndSlot, required this.plannedMeal});

  final String dayAndSlot;
  final PlannedMeal plannedMeal;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String label = switch (plannedMeal.status) {
      PlanStatus.recipe => plannedMeal.recipeId ?? 'Recipe',
      PlanStatus.skip => 'Skip',
      PlanStatus.takeout => 'Takeout',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            Icon(Icons.restaurant_outlined, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(dayAndSlot)),
            Text(label, style: theme.textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}

class _PlannerDayCard extends StatelessWidget {
  const _PlannerDayCard({required this.day, required this.slots, required this.valueFor, required this.options, required this.onChanged});

  final String day;
  final List<String> slots;
  final PlannedMeal Function(String slot) valueFor;
  final List<DropdownMenuItem<String>> options;
  final void Function(String slot, String value) onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(day, style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            for (final String slot in slots)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: <Widget>[
                    SizedBox(width: 92, child: Text(slot)),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _currentValue(valueFor(slot)),
                        items: options,
                        onChanged: (String? value) {
                          if (value != null) onChanged(slot, value);
                        },
                        decoration: const InputDecoration(border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _currentValue(PlannedMeal meal) {
    return switch (meal.status) {
      PlanStatus.recipe => meal.recipeId ?? 'takeout',
      PlanStatus.skip => 'skip',
      PlanStatus.takeout => 'takeout',
    };
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(subtitle),
          ],
        ),
      ),
    );
  }
}

class _FieldCard extends StatelessWidget {
  const _FieldCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.action, this.onTap});

  final String title;
  final String action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        TextButton(onPressed: onTap, child: Text(action)),
      ],
    );
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.recipe, required this.onTap, required this.highlight});

  final Recipe recipe;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(child: Text(recipe.title, style: theme.textTheme.titleLarge)),
                  Chip(label: Text(recipe.mealType)),
                ],
              ),
              const SizedBox(height: 6),
              Text('${recipe.portions} • ${recipe.prepTime} • ${recipe.cookTime}'),
              const SizedBox(height: 8),
              Text(recipe.tags.join(' • ')),
              const SizedBox(height: 10),
              Text(recipe.ingredients.join(', ')),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookOverviewPage extends StatelessWidget {
  const _BookOverviewPage({required this.recipe, required this.bgColor, required this.textColor, required this.accentColor, required this.lavender});

  final Recipe recipe;
  final Color bgColor;
  final Color textColor;
  final Color accentColor;
  final Color lavender;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: bgColor,
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(color: accentColor, borderRadius: BorderRadius.circular(20)),
            child: Text(recipe.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF344155))),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: lavender.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(12)),
            child: Text(recipe.mealType, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textColor)),
          ),
          const SizedBox(height: 24),
          _BookInfoRow(icon: Icons.people_outline, label: recipe.portions, textColor: textColor),
          const SizedBox(height: 12),
          _BookInfoRow(icon: Icons.timer_outlined, label: 'Prep: ${recipe.prepTime}', textColor: textColor),
          const SizedBox(height: 12),
          _BookInfoRow(icon: Icons.local_fire_department_outlined, label: 'Cook: ${recipe.cookTime}', textColor: textColor),
          const SizedBox(height: 28),
          Text('Tags', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: lavender)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: recipe.tags.map((String tag) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: lavender.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
              child: Text(tag, style: TextStyle(fontSize: 13, color: textColor)),
            )).toList(growable: false),
          ),
        ],
      ),
    );
  }
}

class _BookInfoRow extends StatelessWidget {
  const _BookInfoRow({required this.icon, required this.label, required this.textColor});

  final IconData icon;
  final String label;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 20, color: const Color(0xFFC3B1E1)),
        const SizedBox(width: 10),
        Text(label, style: TextStyle(fontSize: 15, color: textColor)),
      ],
    );
  }
}

class _BookIngredientsPage extends StatelessWidget {
  const _BookIngredientsPage({required this.recipe, required this.bgColor, required this.textColor, required this.lavender});

  final Recipe recipe;
  final Color bgColor;
  final Color textColor;
  final Color lavender;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: bgColor,
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Ingredients', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: lavender)),
          const SizedBox(height: 6),
          Container(width: 40, height: 3, color: lavender),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.builder(
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recipe.ingredients.length,
              itemBuilder: (BuildContext context, int index) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(top: 6, right: 12),
                        decoration: BoxDecoration(color: const Color(0xFFFDE74C), shape: BoxShape.circle),
                      ),
                      Expanded(
                        child: Text(recipe.ingredients[index], style: TextStyle(fontSize: 15, color: textColor, height: 1.4)),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BookInstructionsPage extends StatelessWidget {
  const _BookInstructionsPage({required this.recipe, required this.bgColor, required this.textColor, required this.lavender});

  final Recipe recipe;
  final Color bgColor;
  final Color textColor;
  final Color lavender;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: bgColor,
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Instructions', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: lavender)),
          const SizedBox(height: 6),
          Container(width: 40, height: 3, color: lavender),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.builder(
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recipe.instructions.length,
              itemBuilder: (BuildContext context, int index) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 28,
                        height: 28,
                        margin: const EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(color: const Color(0xFFC3B1E1), borderRadius: BorderRadius.circular(8)),
                        child: Center(child: Text('${index + 1}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white))),
                      ),
                      Expanded(
                        child: Text(recipe.instructions[index], style: TextStyle(fontSize: 15, color: textColor, height: 1.4)),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class RecipeFlipbookView extends StatefulWidget {
  const RecipeFlipbookView({super.key, required this.recipes, required this.themeMode});

  final List<Recipe> recipes;
  final ThemeMode themeMode;

  @override
  State<RecipeFlipbookView> createState() => _RecipeFlipbookViewState();
}

class _RecipeFlipbookViewState extends State<RecipeFlipbookView> {
  late final List<_BookPageData> _pages;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pages = _buildRecipePages(widget.recipes, widget.themeMode);
  }

  @override
  Widget build(BuildContext context) {
    if (_pages.isEmpty) {
      return Center(
        child: Text(
          'No recipes yet. Add some in the Cookbook!',
          style: TextStyle(fontSize: 16, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6)),
        ),
      );
    }

    final bool dark = widget.themeMode == ThemeMode.dark;
    final Color bgColor = dark ? const Color(0xFF09131D) : const Color(0xFFF4F4F9);

    return Column(
      children: <Widget>[
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: PageFlipWidget(
              itemCount: _pages.length,
              itemBuilder: (BuildContext context, int index) => _pages[index].content,
              config: PageFlipConfig(
                backgroundColor: bgColor,
                sensitivity: 0.5,
                cutoffForward: 0.35,
                cutoffPrevious: 0.5,
              ),
              onPageChanged: (int index) {
                setState(() => _currentPage = index);
              },
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              IconButton(
                onPressed: _currentPage > 0 ? () => setState(() => _currentPage = _currentPage - 1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Column(
                children: <Widget>[
                  Text(
                    _pages[_currentPage].recipeTitle,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Page ${_currentPage + 1} of ${_pages.length}',
                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5)),
                  ),
                ],
              ),
              IconButton(
                onPressed: _currentPage < _pages.length - 1 ? () => setState(() => _currentPage = _currentPage + 1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
      ],
    );
  }
}