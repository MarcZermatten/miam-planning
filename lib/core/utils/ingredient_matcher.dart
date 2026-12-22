/// Comparaison de noms d'ingredients (frigo vs recettes, liste de courses...)
///
/// Remplace l'ancien test `a.contains(b) || b.contains(a)` qui generait des
/// faux positifs : "sauce tomate" au frigo masquait "tomate" de la liste de
/// courses, "beurre demi-sel" faisait croire qu'on avait du "sel".
///
/// Strategie : egalite des noms normalises (minuscules, sans accents, au
/// singulier), sinon egalite du mot principal. En francais le nom vient en
/// tete ("tomates cerises" -> "tomate", "huile d'olive" -> "huile"), donc
/// "sauce tomate" (tete: "sauce") ne matche plus "tomate".
class IngredientMatcher {
  IngredientMatcher._();

  static const _stopWords = {
    'de', 'du', 'des', 'le', 'la', 'les', 'un', 'une',
    'd', 'l', 'a', 'au', 'aux', 'en', 'et',
  };

  static const _diacritics = {
    'à': 'a', 'â': 'a', 'ä': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'î': 'i', 'ï': 'i',
    'ô': 'o', 'ö': 'o',
    'ù': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c', 'œ': 'oe',
  };

  /// Minuscules, sans accents, espaces normalises
  static String normalize(String name) {
    var result = name.toLowerCase().trim();
    _diacritics.forEach((accented, plain) {
      result = result.replaceAll(accented, plain);
    });
    return result;
  }

  static String _singular(String word) {
    if (word.length > 3 && (word.endsWith('s') || word.endsWith('x'))) {
      return word.substring(0, word.length - 1);
    }
    return word;
  }

  /// Noms composes dont le premier mot trompe : une pomme de terre n'est pas
  /// une pomme, ni une patate douce une pomme de terre
  static final _compounds = {
    RegExp(r'\bpatates? douces?\b'): 'patatedouce',
    RegExp(r'\b(?:pommes? de terre|patates?)\b'): 'pommedeterre',
    RegExp(r'\bfruits? de mer\b'): 'fruitdemer',
    RegExp(r'\bpetits?[ -]pois\b'): 'petitpois',
    RegExp(r'\b(noix|laits?|cremes?) de coco\b'): 'coco',
  };

  static List<String> _words(String name) {
    var text = normalize(name);
    _compounds.forEach((pattern, word) => text = text.replaceAll(pattern, word));
    return text
        .split(RegExp(r"[\s'’\-,\.]+"))
        .where((w) => w.isNotEmpty && !_stopWords.contains(w))
        .map(_singular)
        .toList();
  }

  /// Cle d'un ingredient : meme nom au singulier et aux accents pres
  static String key(String name) {
    final words = _words(name);
    return words.isEmpty ? normalize(name) : words.join(' ');
  }

  /// Vrai si l'un precise l'autre ("oignon" / "oignon rouge")
  static bool isVariant(String a, String b) {
    final wordsA = _words(a).toSet();
    final wordsB = _words(b).toSet();
    if (wordsA.isEmpty || wordsB.isEmpty || key(a) == key(b)) return false;
    return headWord(a) == headWord(b) &&
        (wordsA.containsAll(wordsB) || wordsB.containsAll(wordsA));
  }

  /// Le stock convient a la recette : meme nom, ou l'un precise l'autre
  static bool isSame(String a, String b) => key(a) == key(b) || isVariant(a, b);

  /// Mot principal d'un nom d'ingredient ("tomates cerises" -> "tomate")
  static String headWord(String name) {
    final words = _words(name);
    return words.isEmpty ? normalize(name) : words.first;
  }

  /// Vrai si les deux noms designent vraisemblablement le meme ingredient
  static bool matches(String a, String b) {
    final wordsA = _words(a);
    final wordsB = _words(b);
    if (wordsA.isEmpty || wordsB.isEmpty) {
      return normalize(a) == normalize(b);
    }
    // Meme nom complet au singulier/accents pres ("Tomates" == "tomate")
    if (wordsA.join(' ') == wordsB.join(' ')) return true;
    // Meme mot principal ("oignon rouge" == "oignons")
    return wordsA.first == wordsB.first;
  }

  /// Vrai si [name] correspond a au moins un element de [available]
  static bool matchesAny(String name, Iterable<String> available) {
    return available.any((a) => matches(name, a));
  }
}
