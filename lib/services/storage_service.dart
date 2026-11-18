import 'package:shared_preferences/shared_preferences.dart';

/// Service de persistance locale basé sur SharedPreferences.
/// Sauvegarde et charge les identifiants uniques des stations de bus favorites.
class StorageService {
  static const String _favoritesKey = 'favorite_bus_stop_ids';

  /// Retourne la liste des identifiants des stations favorites sauvegardées.
  Future<List<String>> getFavoriteStopIds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_favoritesKey) ?? <String>[];
  }

  /// Vérifie si un arrêt fait partie des favoris enregistrés.
  Future<bool> isFavoriteStop(String stopId) async {
    final list = await getFavoriteStopIds();
    return list.contains(stopId);
  }

  /// Bascule l'état d'un arrêt dans les favoris :
  /// l'ajoute s'il n'existe pas, ou le retire s'il est déjà présent (évite tout doublon).
  /// Sauvegarde via SharedPreferences.setStringList() et retourne le nouvel état.
  Future<bool> toggleFavoriteStop(String stopId) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> currentList =
        List<String>.from(prefs.getStringList(_favoritesKey) ?? <String>[]);

    final bool isAlreadyFav = currentList.contains(stopId);
    if (isAlreadyFav) {
      currentList.remove(stopId);
    } else {
      currentList.add(stopId);
    }

    await prefs.setStringList(_favoritesKey, currentList);
    return !isAlreadyFav; // Retourne true si maintenant favori, false si retiré
  }
}
