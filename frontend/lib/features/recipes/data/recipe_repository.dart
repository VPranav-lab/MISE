import '../../pantry/models/pantry_item.dart';
import '../models/recipe.dart';

/// Source of recipes. The backend will provide its recipe dataset later
/// (handover p. 5); screens only use this interface.
abstract interface class RecipeRepository {
  Future<List<Recipe>> list();
}

/// Built-in recipes for the demo. Amounts use pantry units where possible
/// so availability and missing quantities can be computed.
class LocalRecipeRepository implements RecipeRepository {
  const LocalRecipeRepository();

  @override
  Future<List<Recipe>> list() async => demoRecipes;
}

const demoRecipes = <Recipe>[
  Recipe(
    id: 'spinach-egg-omelette',
    title: 'Spinach & Egg Omelette',
    minutes: 20,
    difficulty: Difficulty.easy,
    ingredients: [
      RecipeIngredient(
        name: 'Eggs',
        amountLabel: '2 pieces',
        needed: 2,
        unit: PantryUnit.pieces,
      ),
      RecipeIngredient(name: 'Spinach', amountLabel: '1 handful'),
      RecipeIngredient(
        name: 'Milk',
        amountLabel: '2 tablespoons',
        needed: 0.03,
        unit: PantryUnit.liters,
      ),
    ],
    steps: [
      RecipeStep(
        title: 'Beat the eggs',
        instruction: 'Crack two eggs into a bowl and whisk until combined.',
      ),
      RecipeStep(
        title: 'Add spinach and salt',
        instruction:
            'Stir in a handful of chopped spinach, the milk and a pinch '
            'of salt.',
      ),
      RecipeStep(
        title: 'Heat the pan',
        instruction:
            'Warm a non-stick pan over medium heat for about one minute.',
      ),
      RecipeStep(
        title: 'Add the mixture to the pan',
        instruction:
            'Pour in the mixture and cook gently for 3–4 minutes, until '
            'the eggs are set.',
      ),
      RecipeStep(
        title: 'Serve the omelette',
        instruction: 'Fold the omelette in half and slide it onto a plate.',
      ),
    ],
  ),
  Recipe(
    id: 'creamy-spinach-pasta',
    title: 'Creamy Spinach Pasta',
    minutes: 20,
    difficulty: Difficulty.easy,
    ingredients: [
      RecipeIngredient(
        name: 'Pasta',
        amountLabel: '1 pack',
        needed: 1,
        unit: PantryUnit.packs,
      ),
      RecipeIngredient(name: 'Spinach', amountLabel: '2 handfuls'),
      RecipeIngredient(
        name: 'Milk',
        amountLabel: '200 ml',
        needed: 0.2,
        unit: PantryUnit.liters,
      ),
      RecipeIngredient(
        name: 'Garlic',
        amountLabel: '2 cloves',
        needed: 1,
        unit: PantryUnit.pieces,
      ),
    ],
    steps: [
      RecipeStep(
        title: 'Cook the pasta',
        instruction: 'Boil the pasta in salted water as written on the pack.',
      ),
      RecipeStep(
        title: 'Soften the garlic',
        instruction: 'Fry the chopped garlic in a little oil for one minute.',
      ),
      RecipeStep(
        title: 'Wilt the spinach',
        instruction: 'Add the spinach and stir until it wilts.',
      ),
      RecipeStep(
        title: 'Make the sauce',
        instruction: 'Pour in the milk and simmer for 3 minutes.',
      ),
      RecipeStep(
        title: 'Mix and serve',
        instruction: 'Drain the pasta, toss it in the sauce and serve.',
      ),
    ],
  ),
  Recipe(
    id: 'tomato-rice-bowl',
    title: 'Tomato Rice Bowl',
    minutes: 30,
    difficulty: Difficulty.easy,
    ingredients: [
      RecipeIngredient(
        name: 'Rice',
        amountLabel: '200 g',
        needed: 0.2,
        unit: PantryUnit.kg,
      ),
      RecipeIngredient(
        name: 'Tomatoes',
        amountLabel: '3 pieces',
        needed: 3,
        unit: PantryUnit.pieces,
      ),
      RecipeIngredient(name: 'Olive oil', amountLabel: '1 tablespoon'),
    ],
    steps: [
      RecipeStep(
        title: 'Rinse the rice',
        instruction: 'Rinse the rice under cold water until it runs clear.',
      ),
      RecipeStep(
        title: 'Cook the rice',
        instruction: 'Simmer it in twice its volume of water for 15 minutes.',
      ),
      RecipeStep(
        title: 'Chop the tomatoes',
        instruction: 'Cut the tomatoes into small cubes.',
      ),
      RecipeStep(
        title: 'Season',
        instruction: 'Mix the tomatoes with the olive oil and a pinch of salt.',
      ),
      RecipeStep(
        title: 'Serve the bowl',
        instruction: 'Spoon the rice into a bowl and top with the tomatoes.',
      ),
    ],
  ),
  Recipe(
    id: 'french-toast',
    title: 'French Toast',
    minutes: 15,
    difficulty: Difficulty.easy,
    ingredients: [
      RecipeIngredient(
        name: 'Bread',
        amountLabel: '4 slices',
        needed: 0.2,
        unit: PantryUnit.kg,
      ),
      RecipeIngredient(
        name: 'Eggs',
        amountLabel: '2 pieces',
        needed: 2,
        unit: PantryUnit.pieces,
      ),
      RecipeIngredient(
        name: 'Milk',
        amountLabel: '100 ml',
        needed: 0.1,
        unit: PantryUnit.liters,
      ),
    ],
    steps: [
      RecipeStep(
        title: 'Whisk',
        instruction: 'Whisk the eggs and milk in a shallow dish.',
      ),
      RecipeStep(
        title: 'Soak the bread',
        instruction: 'Dip each slice for a few seconds on both sides.',
      ),
      RecipeStep(
        title: 'Heat the pan',
        instruction: 'Warm a pan with a little butter over medium heat.',
      ),
      RecipeStep(
        title: 'Cook',
        instruction: 'Cook each slice 2 minutes per side until golden.',
      ),
      RecipeStep(
        title: 'Serve',
        instruction: 'Serve warm, with fruit or a little sugar.',
      ),
    ],
  ),
  Recipe(
    id: 'vegetable-rice-soup',
    title: 'Vegetable Rice Soup',
    minutes: 40,
    difficulty: Difficulty.medium,
    ingredients: [
      RecipeIngredient(
        name: 'Rice',
        amountLabel: '100 g',
        needed: 0.1,
        unit: PantryUnit.kg,
      ),
      RecipeIngredient(
        name: 'Tomatoes',
        amountLabel: '2 pieces',
        needed: 2,
        unit: PantryUnit.pieces,
      ),
      RecipeIngredient(name: 'Spinach', amountLabel: '1 handful'),
      RecipeIngredient(
        name: 'Carrots',
        amountLabel: '2 pieces',
        needed: 2,
        unit: PantryUnit.pieces,
      ),
    ],
    steps: [
      RecipeStep(
        title: 'Chop the vegetables',
        instruction: 'Dice the carrots and tomatoes.',
      ),
      RecipeStep(
        title: 'Start the soup',
        instruction: 'Simmer the carrots in 1 litre of water for 10 minutes.',
      ),
      RecipeStep(
        title: 'Add the rice',
        instruction: 'Add the rice and tomatoes and cook for 15 minutes.',
      ),
      RecipeStep(
        title: 'Add the spinach',
        instruction: 'Stir in the spinach for the last 2 minutes.',
      ),
      RecipeStep(
        title: 'Serve',
        instruction: 'Season with a pinch of salt and serve hot.',
      ),
    ],
  ),
];
