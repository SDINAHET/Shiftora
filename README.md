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

## APK bêta Android v0.3.0
Branche `feat/android-beta-v0.3`. Accueil avec prochain poste et heures du mois, planning semaine/mois, saisie manuelle d'une date passée et de deux horaires, pause/taux, report d'un poste prévu en réel sans doublonner les statistiques. Chronomètre facultatif ; son timestamp est relu au redémarrage de l'app. Pas besoin de service de fond en permanence. Historique local avec édition/suppression et contrôle de chevauchement sur le même type. Réglages taux/pause par défaut ; sauvegarde JSON via presse-papiers et import non destructif (données des postes uniquement). En cas de changement manuel de l'heure du système, vérifier le pointage ; une journée est limitée à moins de 24 h. Les données restent sur le téléphone. Les calculs bruts sont indicatifs et excluent les majorations légales.

Le workflow construit `shiftora-v0.3.0-debug-apk`, avec checksum, sans release, durée de conservation 7 jours. Les clés debug éphémères peuvent être différentes d'une compilation à l'autre ; sauvegarder les relevés avant toute désinstallation.

## Bêta 0.4 – Contrats et rémunération

- Bêta entièrement gratuite, sans compte, sans publicité ni serveur.
- Saisie manuelle des heures passées, chronomètre persistant, planning semaine/mois.
- Contrats locaux, cycles 2×8, 3×8, bureau ou personnalisés, évolutions du taux datées.
- Estimations brutes (base, nuit, froid) et paniers distincts, dates indicatives de versement.
- Import Android PDF ou image via ML Kit embarqué : maximum 20 Mo, 6 pages PDF, reconnaissance des champs explicitement libellés, validation manuelle obligatoire. Pas de stockage du document source.
- Calcul indicatif : pas de paie réglementaire, cotisations, heures supplémentaires, IFM/ICCP ou gestion complète des conventions. Hors ligne, aucune API payante.
- APK debug GitHub Actions, non destiné à la distribution commerciale. Sauvegarder le JSON avant désinstallation.

## Bêta 0.5 – Accueil Zen

Accueil compact : rémunération projetée, montant réel, heures, dernier mois, paie et prochain poste réunis sur un écran courant (360 × 720 dp). Thème vert sauge, mode sombre automatique, accès rapide en un geste, contrat éditable en quatre sections. Défilement de secours pour petits écrans et gros texte. APK de test Android ARM64, vérification de signature en CI. Les signatures debug des builds CI peuvent différer : sauvegarder les données avant toute désinstallation.

## Bêta 0.6 – Identité Shiftora

Identité originale Shiftora : deux bandes imbriquées représentent les rotations de travail. Icône Android adaptative, marque identique dans l'application. Thème clair, sombre ou système, mémorisé localement. Accueil à cartes regroupées, semaine interactive et accès direct au planning; données et fonctionnalités 0.5 conservées. Aucune publicité ni abonnement actif.

## Bêta 0.7 – International
FR / EN / ES, sélection explicite ou langue système. Paramètres centralisés : thème, langue, début de semaine, devise (avant les premiers relevés), animations, réglages par défaut et sauvegarde. Calendrier avec jours adjacents, indicateurs prévus/réels et balayage. Transitions courtes désactivables. La devise est unique par profil et n'effectue aucune conversion; les archives d'une autre devise sont refusées. Les calculs restent indicatifs; aucune fiscalité ou règle de droit du travail par pays, et OCR de dates principalement français.
