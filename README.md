# BusTrack Map — Application Mobile de Suivi et Estimation de Trajet de Bus

- **Étudiante :** Amira Hedyaoui (ING A3 grp 02) — ISSAT Sousse
- **Cadre :** Examen TP Développement Mobile — Semestre 1 (2026/2027)
- **Sujet validé :** BusTrack Map — Station proche, tracé sur carte et estimation de trajet

---

## 1. Présentation de l'application
**BusTrack Map** est une application mobile développée sous Flutter (Dart) destinée aux usagers des transports en commun dans la région de Sousse. Elle permet de :
1. **Localiser automatiquement la station de bus la plus proche** en calculant la distance orthodromique (formule mathématique de Haversine) et le temps de marche estimé, avec bascule vers un clic manuel sur la carte en cas de refus du GPS.
2. **Visualiser sur une carte OpenStreetMap interactive** le tracé complet d'une ligne de bus (`Polyline`), ses arrêts numérotés et la position simulée du bus virtuel en temps réel.
3. **Planifier un trajet et estimer le temps d'attente et de voyage** entre un arrêt de départ et un arrêt d'arrivée, avec calcul du tarif et gestion des lignes hors service.
4. **Enregistrer des stations en favoris de manière persistante** (`SharedPreferences`) et activer un compte à rebours visuel d'alerte avant l'arrivée du bus.

L'application fonctionne à **100 % sans clé API payante ni abonnement réseau propriétaire**.

---

## 2. Environnement technique & Versions exactes

- **Système d'exploitation de test :** Windows 10 / 11 & Android (API 28+)
- **Flutter SDK :** `3.47.8` (Channel stable)
- **Dart SDK :** `3.13.7`
- **Dépendances principales (`projet/pubspec.yaml`) :**
  - `flutter_map: ^8.3.2` : moteur cartographique interactif basé sur OpenStreetMap.
  - `latlong2: ^0.10.1` : structures et calculs géographiques `LatLng`.
  - `geolocator: ^14.1.2` : récupération de la position GPS et gestion des permissions de localisation.
  - `shared_preferences: ^2.5.6` : persistance locale clé-valeur pour les stations favorites.

---

## 3. Prérequis et Procédure d'installation & Lancement

Depuis un dossier ZIP fraîchement extrait :

### Prérequis
- Avoir installé le SDK Flutter (`>= 3.13.0`) et configuré les variables d'environnement (`PATH`).
- Avoir un émulateur Android lancé ou un smartphone Android connecté en mode débogage USB (ou Chrome / Edge pour le mode web/desktop).

### Commandes d'installation et de build
Ouvrez un terminal dans le dossier racine extrait :

```bash
# 1. Se déplacer dans le dossier du projet Flutter
cd projet

# 2. Récupérer l'ensemble des dépendances
flutter pub get

# 3. Vérifier la conformité du code (0 avertissement, 0 erreur)
flutter analyze

# 4. Exécuter l'intégralité de la suite de tests automatisés (13 tests)
flutter test

# 5. Lancer l'application sur votre appareil ou émulateur
flutter run
```

---

## 4. Jeu de données de démonstration (Sousse)

Les données locales sont définies dans `projet/lib/data/mock_bus_data.dart` et s'appuient sur des coordonnées GPS réelles de Sousse :

| Ligne | Libellé de la ligne | Arrêts desservis (ordonnés) | Fréquence | Amplitude horaire | Tarif |
| :--- | :--- | :--- | :---: | :---: | :---: |
| **Ligne 12** | Gare Sousse - ISSAT - Kalâa Kébira | Gare Sousse Ville $\rightarrow$ Bab Bhar $\rightarrow$ Avenue Mohamed V $\rightarrow$ ISSAT Sousse $\rightarrow$ Kalâa Kébira Centre | 20 min | 06h00 – 21h00 | 0.950 TND |
| **Ligne 4** | Bab Bhar - Sahloul Hôpital | Bab Bhar $\rightarrow$ Hôpital Farhat Hached $\rightarrow$ CHU Sahloul $\rightarrow$ Faculté de Médecine Sahloul | 15 min | 06h00 – 22h00 | 0.750 TND |
| **Ligne 8** | Sousse Centre - Hammam Sousse | Gare Sousse Ville $\rightarrow$ Bab Bhar $\rightarrow$ Hôpital Farhat Hached $\rightarrow$ Khézama Est $\rightarrow$ Hammam Sousse Plage $\rightarrow$ Hammam Sousse Centre | 12 min | 05h00 – 23h00 | 0.850 TND |

*Arrêts partagés pour correspondances :* `Gare Sousse Ville`, `Bab Bhar (Place des Martyrs)` et `Hôpital Farhat Hached`.

---

## 5. Parcours et scénarios testables

### Les 4 actions validées :
1. **Action 1 (Station proche & Distance) :** Ouvrez l'application (Vue 1). Le GPS calcule la distance en mètres (Haversine) et le temps de marche jusqu'à l'arrêt le plus proche (ex: ISSAT ou Gare Sousse).
2. **Action 2 (Visualisation de la ligne & Bus virtuel) :** Dans la liste des lignes, cliquez sur **Ligne 12**. La Vue 2 affiche le tracé complet en bleu (`Polyline`), les arrêts numérotés et l'icône verte du bus virtuel en déplacement interpolé. Cliquez sur **« Actualiser »** pour observer l'avancement.
3. **Action 3 (Calculateur de trajet) :** Ouvrez le calculateur (icône itinéraire en haut ou bannière en bas). Choisissez la **Ligne 12**, départ **Gare Sousse Ville**, arrivée **ISSAT Sousse**. Cliquez sur **« Estimer le trajet »** : l'application affiche 9 min de trajet (3 arrêts $\times$ 3 min), l'attente du prochain bus et le prix du ticket (0.950 TND).
4. **Action 4 (Favoris & Alerte) :** 
   - Cliquez sur l'icône cœur d'une station (sur la carte ou dans le détail).
   - Ouvrez le calculateur : la station apparaît dans **« Mes Stations Favorites »** et persiste même après fermeture/réouverture de l'application.
   - Cliquez sur le bouton alerte (60s) : le compte à rebours décompte chaque seconde et affiche une boîte de dialogue à 0.

### Les 2 cas négatifs obligatoires (M5) :
1. **Cas négatif 1 (GPS refusé ou désactivé) :** Désactivez le GPS ou refusez la permission. L'application affiche un bandeau ambré d'information sans crasher. Touchez n'importe quel point de la carte pour placer manuellement votre position : la station la plus proche est immédiatement recalculée.
2. **Cas négatif 2 (Départ == Arrivée / Champs vides / Hors service) :** Dans le calculateur, cliquez directement sur « Estimer » sans choisir d'arrêt, ou choisissez Départ = Arrivée. L'application affiche un encadré d'erreur rouge clair sans crasher. Si l'heure courante dépasse l'horaire de fermeture, un avertissement orange indique que la ligne est hors service.

---

## 6. Limitations connues

1. **Jeu de données simulé localement :** Les lignes et horaires sont stockés localement dans `mock_bus_data.dart`. Ils ne proviennent pas d'une API temps réel GTFS de la société de transport de Sousse (STS).
2. **Affichage graphique des tuiles OpenStreetMap :** Le téléchargement des tuiles cartographiques (.png) nécessite un accès internet de base. En revanche, **l'ensemble des algorithmes (Haversine, recherche linéaire, bus virtuel, compte à rebours et favoris SharedPreferences) fonctionne 100 % hors-ligne**.
