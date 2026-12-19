# Pathbar pour macOS

**Colle un chemin, retrouve ton dossier et déplace tes fichiers entre deux panneaux.**

[Accueil en anglais](../README.md) · [Contribuer](../CONTRIBUTING.md) · [Versions](../CHANGELOG.md)

![Démo de Pathbar](media/pathbar.gif)

## Installer la bêta 0.4.2

L’app cible macOS 13 ou ultérieur. La version locale est signée à titre de développement, sans notarisation. Pour compiler, extrais les sources, ouvre Terminal dans leur dossier puis exécute les commandes suivantes. Installe au préalable les outils de ligne de commande Xcode via `xcode-select --install` si nécessaire.

```sh
./build.sh
open -R ../Pathbar.app
```

Le Finder sélectionne l’app compilée. Glisse-la dans Applications avant de l’ouvrir pour autoriser la copie que tu utiliseras. Le Finder reste en place. Pour désinstaller, quitte et retire l’app.

### Premier lancement et accès aux dossiers

Chaque utilisateur du Mac voit l’écran de configuration une seule fois. **Continuer** conserve les demandes par dossier protégé.

Pour limiter ces demandes, tu peux choisir **Accès complet au disque**. Cette autorisation facultative inclut des données sensibles comme tes e-mails et tes messages. Réserve-la à une version de confiance.

1. Clique sur **Configurer l’accès complet au disque…**. Le Finder sélectionne l’app en cours et Pathbar ouvre les Réglages Système.
2. Dans **Confidentialité et sécurité → Accès complet au disque**, active Pathbar. Si l’app est absente, glisse la copie sélectionnée dans la liste ou utilise **+**. Valide dans macOS et relance Pathbar si demandé.
3. Pour retrouver cet écran, utilise **Pathbar → Accès aux dossiers…**. Tu peux retirer l’autorisation dans les mêmes réglages système. Après recompilation, une nouvelle validation peut être nécessaire.

Pathbar mémorise uniquement l’affichage de cet écran. Seul macOS peut accorder l’accès. [Guide Apple des autorisations](https://support.apple.com/fr-fr/149699)

## Prise en main

- **⌘L** permet de saisir un chemin comme `~/Documents`, un chemin relatif ou une adresse locale `file://`. Tab complète une suggestion. Entrée ouvre un dossier ou sélectionne un fichier dans son dossier. Échap rétablit l’adresse.
- **⌘F** recherche par nom. Active ou désactive les sous-dossiers. Au-delà de 500 correspondances, « Afficher tous les résultats » relance la recherche complète.
- **Clic droit** sur un dossier puis « Ouvrir à côté » pour travailler entre deux emplacements. Le contour et la coche indiquent la source. Vérifie la destination indiquée par le bouton. Tab change de panneau. ⌘⇧S revient à une seule vue.
- **⌘1** alterne liste et grille. Espace ouvre Coup d’œil. ⌘T crée un onglet. ⌘W le ferme et ⌘⇧T le rouvre. Le menu Pathbar permet de restaurer les onglets au lancement. L’option est désactivée par défaut. La désactiver efface la session enregistrée.
- **⌘C, ⌘X, ⌘V** copient, coupent et collent. ⌘⌥C copie les chemins. ⌘⇧D duplique. F2 renomme. ⌘N crée un fichier et ⌘⇧N un dossier. ⌘⌫ demande confirmation avant la mise à la Corbeille.
- **⌘Z** dans la liste annule une opération. Après avoir créé puis renommé un fichier, utilise deux fois ⌘Z pour annuler les deux opérations. Les 30 derniers lots restent en mémoire pendant la session. Si un lot bloque, tu peux passer son annulation pour revenir aux précédents. Vérifie les chemins avant de confirmer.
- **Finder et Terminal** permettent d’ouvrir un dossier avec le service « Ouvrir dans Pathbar » après installation, en glissant le dossier sur l’app, via `open -a Pathbar .` ou avec le lanceur `./bin/pathbar .` fourni dans les sources.

## Points à connaître

Si tu sélectionnes un dossier et son contenu dans une recherche, Pathbar traite le dossier une seule fois lors des transferts et de la mise à la Corbeille.

Le glisser-déposer interne déplace, ⌥ force la copie. Depuis Finder, les dépôts copient. Entre volumes, Pathbar copie et compare les données des fichiers puis place l’original à la Corbeille. En cas d’échec, vérifie les deux emplacements et les dernières erreurs. N’utilise pas ta seule copie pour un premier essai. La progression mesure les octets copiés pour l’élément en cours. L’analyse et la vérification peuvent prolonger l’opération.

Les huit langues sont intégrées. Les vrais chemins restent inchangés. Les favoris et, si tu l’actives, la session sont enregistrés localement. Les rapports d’erreur peuvent contenir des chemins personnels. Pense à les anonymiser.

Projet de Quentin Drack sous [licence MIT](../LICENSE).
