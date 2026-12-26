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

## APK bêta Android v0.2.0

Sur la branche `feat/android-beta-v0.2`, le workflow **Android beta (debug APK)** génère le projet Android, analyse, teste et construit un APK debug signé avec une clé de débogage éphémère. Aucun secret, signature commerciale ni release GitHub/Play Store. Récupérer l'artefact ZIP `shiftora-v0.2.0-debug-apk` dans le run Actions réussi (rétention 7 jours). Extraire le fichier APK, vérifier SHA256SUMS.txt, installer sur un téléphone de test. Autoriser ponctuellement l'installation depuis la source utilisée, puis retirer cette autorisation. Une prochaine compilation peut avoir une clé debug différente et nécessiter de désinstaller la précédente (perte de données locales).

Nouveautés : cycles 2×8 / 3×8 / 4–4, prévisualisation et protection des jours existants ; pointage avec reprise après fermeture et séparation prévu/réel ; carte prochain poste ; export CSV par presse-papiers. Horaires de cycle prédéfinis, pas de calcul des majorations légales. Les abonnements, notifications et régies publicitaires restent à intégrer. Le stockage v2 migre le format v1 au premier enregistrement. Le changement de smartphone et les sauvegardes chiffrées ne sont pas encore pris en charge.
