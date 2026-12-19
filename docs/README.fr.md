<p align="center"><img src="media/icon.png" width="82" height="82" alt=""></p>
<h1 align="center">Pathbar</h1>
<p align="center"><strong>Un gestionnaire de fichiers natif à deux panneaux pour macOS</strong><br>
Colle un chemin dans la barre d’adresse, retrouve le fichier et ouvre le dossier de destination juste à côté.</p>

<p align="center"><a href="https://quentin-drack.github.io/Pathbar/fr/"><strong>Site</strong></a> · <a href="https://quentin-drack.github.io/Pathbar/fr/coller-chemin-mac/">Démo de 10 s</a> · <a href="#installation"><strong>Compiler la bêta</strong></a> · <a href="#captures">Captures</a> · <a href="#raccourcis">Raccourcis</a> · <a href="../README.md">English</a></p>

![Pathbar sélectionne Location notes.md dans Studio, le copie dans Delivery et annule la copie.](media/pathbar.gif)

<p align="center">Par <strong>Quentin Drack</strong> · Swift et AppKit · macOS 13+ · <a href="../LICENSE">Licence MIT</a></p>

## Ouvrir un chemin sur Mac

Tu reçois le chemin d’un fichier rangé dans plusieurs sous-dossiers. Appuie sur **⌘L**, colle le chemin et valide avec **Entrée**. Pathbar sélectionne le fichier dans son dossier. Tu peux examiner les fichiers voisins avant de l’ouvrir.

Essaie `~/Downloads` pour ouvrir un dossier. Pathbar accepte aussi les chemins relatifs et les adresses locales `file://`. **Tab** complète la saisie et **Échap** rétablit le chemin courant.

## Installation

**La bêta 0.4.2 se compile à partir des sources** sur macOS 13 ou ultérieur. La version notarisée reste à venir.

1. [Télécharge les sources de la version 0.4.2](https://github.com/quentin-drack/Pathbar/releases/download/v0.4.2/Pathbar-0.4.2.zip) puis extrais le ZIP. Consulte les [notes de version et l’empreinte SHA-256](https://github.com/quentin-drack/Pathbar/releases/tag/v0.4.2).
2. Ouvre Terminal dans le dossier extrait. Si nécessaire, installe les outils de ligne de commande Xcode avec `xcode-select --install`.
3. Compile l’app et affiche-la dans le Finder.

```sh
./build.sh
open -R ../Pathbar.app
```

Glisse **Pathbar.app** dans Applications puis ouvre cette copie. **Continuer** conserve les demandes par dossier. [L’accès complet au disque](#autorisations) est facultatif. Le Finder reste ton gestionnaire par défaut. Pour désinstaller Pathbar, quitte l’app puis retire-la.

## Travailler dans deux dossiers côte à côte

Fais un clic droit sur un dossier ou un raccourci et choisis **Ouvrir à côté**. La coche et le contour signalent le panneau actif. Appuie sur **Tab** pour changer de côté. Les boutons de copie et de déplacement indiquent la destination.

![Le dossier Studio à gauche et le dossier Delivery à droite après la copie du fichier.](media/split.png)

Pour essayer, copie un fichier de test dans l’autre panneau. Depuis la liste, appuie sur **⌘Z** et vérifie les chemins avant de confirmer. La copie part à la Corbeille et l’original reste en place.

## Revenir aux résultats d’une recherche

Avec **⌘F**, cherche une partie du nom d’un fichier. Dans la démo, `Cove` trouve quatre fichiers dans quatre dossiers. Fais un clic droit sur un résultat puis choisis **Ouvrir le dossier parent**. Reviens en arrière avec **⌥←** pour retrouver la recherche et la sélection. **⌘1** affiche les résultats en grille.

![Recherche de Cove, ouverture du dossier Boards, retour aux résultats et passage en grille.](media/search.gif)

## Captures

Chaque image s’ouvre en grand. Les fichiers et les dossiers sont fictifs, sur un volume de démonstration nommé `Fieldwork`. Seul le contenu de la fenêtre a été enregistré. Les légendes et les contours colorés guident la lecture des GIF en anglais.

| Barre d’adresse | Deux panneaux |
| --- | --- |
| [![Sélection par chemin](media/path.png)](media/path.png) | [![Copie vers Delivery](media/split.png)](media/split.png) |
| **Recherche par nom** | **Grille en mode clair** |
| [![Emplacements des résultats](media/search.png)](media/search.png) | [![Fichiers et miniatures](media/grid.png)](media/grid.png) |

## Raccourcis

- **⌘L** permet de saisir un chemin comme `~/Documents`, un chemin relatif ou une adresse locale `file://`. Tab complète une suggestion. Entrée ouvre un dossier ou sélectionne un fichier dans son dossier. Échap rétablit l’adresse.
- **⌘F** recherche par nom. Active ou désactive les sous-dossiers. Au-delà de 500 correspondances, « Afficher tous les résultats » relance la recherche complète.
- **Clic droit** sur un dossier puis « Ouvrir à côté » pour travailler entre deux emplacements. Le contour et la coche indiquent la source. Vérifie la destination indiquée par le bouton. Tab change de panneau. ⌘⇧S revient à une seule vue.
- **⌘1** alterne liste et grille. Espace ouvre Coup d’œil. ⌘T crée un onglet. ⌘W le ferme et ⌘⇧T le rouvre. Le menu Pathbar permet de restaurer les onglets au lancement. L’option est désactivée par défaut. La désactiver efface la session enregistrée.
- **⌘C, ⌘X, ⌘V** copient, coupent et collent. ⌘⌥C copie les chemins. ⌘⇧D duplique. F2 renomme. ⌘N crée un fichier et ⌘⇧N un dossier. ⌘⌫ demande confirmation avant la mise à la Corbeille.
- **⌘Z** dans la liste annule une opération. Après avoir créé puis renommé un fichier, utilise deux fois ⌘Z pour annuler les deux opérations. Les 30 derniers lots restent en mémoire pendant la session. Si un lot bloque, tu peux passer son annulation pour revenir aux précédents. Vérifie les chemins avant de confirmer.
- **Finder et Terminal** permettent d’ouvrir un dossier avec le service « Ouvrir dans Pathbar » après installation, en glissant le dossier sur l’app, via `open -a Pathbar .` ou avec le lanceur `./bin/pathbar .` fourni dans les sources.

## Autorisations

Chaque utilisateur du Mac voit l’écran de configuration une seule fois. **Continuer** conserve les demandes par dossier protégé.

Pour limiter ces demandes, tu peux choisir **Accès complet au disque**. Cette autorisation facultative inclut des données sensibles comme tes e-mails et tes messages. Réserve-la à une version de confiance.

1. Clique sur **Configurer l’accès complet au disque…**. Le Finder sélectionne l’app en cours et Pathbar ouvre les Réglages Système.
2. Dans **Confidentialité et sécurité → Accès complet au disque**, active Pathbar. Si l’app est absente, glisse la copie sélectionnée dans la liste ou utilise **+**. Valide dans macOS et relance Pathbar si demandé.
3. Pour retrouver cet écran, utilise **Pathbar → Accès aux dossiers…**. Tu peux retirer l’autorisation dans les mêmes réglages système. Après recompilation, une nouvelle validation peut être nécessaire.

Pathbar mémorise uniquement l’affichage de cet écran. Seul macOS peut accorder l’accès. [Guide Apple des autorisations](https://support.apple.com/fr-fr/149699)

## Points à connaître

Si tu sélectionnes un dossier et son contenu dans une recherche, Pathbar traite le dossier une seule fois lors des transferts et de la mise à la Corbeille.

Le glisser-déposer interne déplace, ⌥ force la copie. Depuis Finder, les dépôts copient. Entre volumes, Pathbar copie et compare les données des fichiers puis place l’original à la Corbeille. En cas d’échec, vérifie les deux emplacements et les dernières erreurs. N’utilise pas ta seule copie pour un premier essai. La progression mesure les octets copiés pour l’élément en cours. L’analyse et la vérification peuvent prolonger l’opération.

Les huit langues sont intégrées. Les vrais chemins restent inchangés. Les favoris et, si tu l’actives, la session sont enregistrés localement. Les rapports d’erreur peuvent contenir des chemins personnels. Pense à les anonymiser.

Projet de Quentin Drack sous [licence MIT](../LICENSE).

[Contribuer](../CONTRIBUTING.md) · [Notes de version](../CHANGELOG.md)
