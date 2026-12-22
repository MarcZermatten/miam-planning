/// App-wide constants
class AppConstants {
  // Meal types (Swiss French terminology)
  // Primary meals: lunch (diner) and dinner (souper)
  static const List<String> defaultMealTypes = [
    'breakfast',
    'lunch',
    'dinner',
    'snack',
  ];

  // Primary meals for planning (diner + souper)
  static const List<String> primaryMealTypes = [
    'lunch',
    'dinner',
  ];

  // Meal labels (Swiss French: diner = midi, souper = soir)
  static const Map<String, String> mealLabels = {
    'breakfast': 'Petit-déjeuner',
    'lunch': 'Dîner',
    'dinner': 'Souper',
    'snack': 'Goûter',
  };

  // Days of week (French)
  static const List<String> weekDays = [
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
    'Dimanche',
  ];

  // Difficulty levels
  static const Map<int, String> difficultyLabels = {
    1: 'Très facile',
    2: 'Facile',
    3: 'Moyen',
    4: 'Difficile',
    5: 'Expert',
  };

  // Common allergies
  static const List<String> commonAllergies = [
    'gluten',
    'lactose',
    'oeufs',
    'arachides',
    'fruits_a_coque',
    'soja',
    'poisson',
    'crustaces',
    'celeri',
    'moutarde',
    'sesame',
    'sulfites',
  ];

}
