# Shiftora

Calendrier de travail mobile, local-first. Version de développement 0.1.0.

## Fonctionnalités initiales

- Calendrier mensuel, navigation et sélection de jour.
- Ajout, modification, suppression de postes, y compris horaires de nuit.
- Calcul des heures payées et d'une estimation du salaire brut.
- Stockage local SharedPreferences (prototype), thème système clair/sombre et navigation mobile en français.

Aucun compte, serveur, publicité ou achat intégré dans cette version. Les écrans Android/iOS natifs sont à générer via Flutter ; le projet est une base de développement, non une application publiée.

## Prérequis et lancement

Installer Flutter stable et Android Studio, puis depuis ce dossier :

```bash
flutter doctor
flutter create --platforms=android,ios --org fr.shiftora --project-name shiftora .
flutter pub get
flutter analyze
flutter test
flutter run
```

Ne pas utiliser --overwrite. Si Flutter crée un test widget de démonstration, le remplacer ou supprimer ce test de démo. iOS nécessite macOS/Xcode. Fixer la version exacte du SDK et valider le package ID avant publication.

## Roadmap

0.2 : SQLite, migrations et cycles personnalisés, conflits d'horaires, exports et pointage.
0.3 : notifications locales, widgets, congés, multi-employeur, règles de calcul configurables.
0.4 : amélioration accessibilité, tests E2E, performance sur appareils réels.
1.0 : intégration Play Billing et StoreKit, restauration des achats, AdMob avec consentement, confidentialité et recette stores.

Les chiffres de rémunération sont des estimations et n'incluent pas les majorations, primes, cotisations et règles de paie. Aucun secret ou fichier utilisateur ne doit être commité.
