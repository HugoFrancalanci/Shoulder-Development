# Plan : organiser E02_Classification par facteurs (29.11.2026)

But de la thèse : étudier tous les facteurs d'investigation du SHR sur la base des
207 épaules, et accueillir de nouvelles données sans refaire l'architecture.
Rôles visés :

- **Solo** : validation d'une épaule (traitement, figures, tests du calcul) ;
- **Multi** : application du même calcul à toute la cohorte ;
- **Registre** : visualiser, comprendre, trier, sélectionner et archiver, par facteur.

Principe retenu : les facteurs décrivent les **données**, les étapes du code
décrivent le **calcul**. Le code garde ses étapes (un C3D nourrit plusieurs
facteurs à la fois) ; le facteur devient une étiquette portée partout, définie à
un seul endroit. Seules les couches d'analyse sont rangées par facteur.

## 1. État actuel (vérifié le 29.11.2026)

### Facteurs et domaines

Définis dans le registre (figure de la scoping review), 5 facteurs et 20 domaines :

| Facteur | Domaines | Source des données |
|---|---|---|
| 1 Paramètres chirurgicaux | Prothèse, Positionnement, Technique chirurgicale, Opération | REDCap |
| 2 Évaluation pré-opératoire | Scores cliniques, Diagnostic, Mouvements, Cinématique, Électromyographie, Force | REDCap, Session.xlsx, MATLAB |
| 3 Caractéristiques du patient | Patient, Posture, Géométrie, Radiographie, Morphologie | Session.xlsx, REDCap (MyShoulder), MATLAB, dossier CT |
| 4 Évaluation post-opératoire | Suivi, Scores cliniques, Complications, Mouvements, Cinématique, Électromyographie, Force | REDCap, Session.xlsx, MATLAB |
| 5 Évaluation du SHR | Système de mesure, Système de coordonnées, Calcul du SHR | MATLAB |

Constats :

- La structure des facteurs et des domaines est écrite **deux fois** :
  `DOMAINES` et `FACTEURS` dans `index.html`, et `domaines.py` (règle notée
  « toute modification d'un domaine se fait dans les deux fichiers »).
- Les sorties MATLAB (`Valeurs\Registre\resultats.csv`) portent une `source`
  (Clinique, Fonctionnel, Quaternion, Posture, Thorax, QualiteCoR,
  QualiteCourbes, Eligibilite et leurs versions Asym), **pas de domaine** : le
  lien source vers domaine n'est écrit nulle part.
- **Aucune valeur de SHR n'arrive dans le registre** : le SHR n'est calculé que
  dans `Multi\Analyses\TPC2_SHR` (ExportSHRCurvesFromDatabase). Le facteur 5 n'a
  aujourd'hui que des états de disponibilité.
- Le domaine Morphologie ne note que la présence des STL (dossier CT), aucune
  valeur.

### Code MATLAB (`1-Processing\Protocol01`)

| Dossier | Rôle | Remarque |
|---|---|---|
| `MAIN_Protocol_01.m`, `userCommands.txt` | Solo : traitement d'une séance | à la racine, mélangés au code commun |
| `Core`, `Init`, `IO` | calcul commun d'une épaule | partagé Solo et Multi |
| `Plot`, `Tests` | Solo : figures et validation | |
| `Multi\Traitement`, `Valeurs`, `Registre`, `Outils` | Multi : cohorte, valeurs, export | `Valeurs\+Modules` = une famille par module |
| `Multi\Analyses\E02_01_Posture`, `TPC2_SHR`, `Controles` | analyses des articles | rangées par projet |
| `Multi\RedCap` | scripts Python d'export REDCap | suivis par git, alors que la copie utilisée est celle d'OneDrive (corrigée pour Walch B0 le 29.11, pas celle du dépôt) |

`CodeVersion.m` calcule l'empreinte de chaque étape sur le **nom** et le contenu
utile des fichiers (pas leur dossier) : déplacer un fichier sans le renommer ne
relance pas le calcul tant que l'ordre des fichiers lus ne change pas. À vérifier
à chaque phase par un run sans recalcul.

## 2. Cible

```
Registre_Epaule\
  facteurs.json            dictionnaire unique : facteurs, domaines, sources, variables
  domaines.py              états des domaines (seul calcul, servi au site)
  index.html               lit /api/facteurs, n'écrit plus la structure
Shoulder_Dev\1-Processing\Protocol01\
  Core\ Init\ IO\          calcul commun d'une épaule (inchangé)
  Solo\                    MAIN_Protocol_01.m, userCommands.txt, Plot\, Tests\
  Multi\
    Traitement\ Valeurs\ Registre\ Outils\ Tests\   (inchangés)
    Valeurs\+Modules\      chaque module déclare ses domaines (en-tête + facteurs.json)
    Analyses\
      F3_Patient\E02_01_Posture\
      F5_SHR\TPC2_SHR\
      Controles\
```

### Le dictionnaire `facteurs.json`

Une entrée par domaine, lue par le site, `domaines.py`, `build_db.py` et MATLAB :

```json
{
  "facteurs": [{"n": 5, "nom": "Évaluation du SHR", "teinte": "neutre"}],
  "domaines": [{
    "nom": "Calcul du SHR", "facteurs": [5], "examens": ["pre", "post"],
    "aide": "Formule 3D de ComputeSHR.m",
    "fiche": [],
    "disponibilite": [["Cinématique", "Scapula"], ["Mouvements", "Analytical 1"]],
    "pipeline": ["SHR"]
  }]
}
```

- `fiche` : groupes ou colonnes des fiches PREOP et POSTOP (sources REDCap,
  Session.xlsx, tuteur) ;
- `disponibilite` : variables du tableau de statut lues par la règle d'état ;
- `pipeline` : sources de `resultats.csv` et `courbes.csv` rattachées au domaine.

Les règles d'état (Complet, Partiel, Absent) restent du code, mais à un seul
endroit (`domaines.py`) ; le site affiche le détail que le serveur lui envoie.

## 3. Phases

Chaque phase se termine par une vérification sans écart avant la suivante.

### Phase 0 : carte du code (aucun déplacement)

- Graphe des dépendances de `Protocol01` et du registre : quelle fonction produit
  quelle variable de sortie, donc quel domaine ; fonctions orphelines ; frontière
  Solo et Multi.
- Outil : l'analyse de dépendances de MATLAB lui-même
  (`matlab.codetools.requiredFilesAndProducts`, appels relevés fonction par
  fonction) et le relevé des sources de `resultats.csv` et `courbes.csv`, sans
  rien installer. graphify (version 8, zip lu le 29.11.2026) ne convient pas : il
  n'a pas d'analyseur MATLAB et lit les `.m` comme de l'Objective-C
  (`extract.py`, `".m": extract_objc`), et il traite `index.html` comme un
  document ; il ne couvrirait que les `.py` du registre. Il tirerait aussi une
  quarantaine de paquets (tree-sitter de 25 langages, yt-dlp, av, nuitka).
- Livrable : `CARTE_FACTEURS.md` (tableau fonction, sortie, source, domaine,
  facteur) ; il sert de base au dictionnaire.

### Phase 1 : dictionnaire unique dans le registre

- Écrire `facteurs.json` depuis `DOMAINES` et `FACTEURS` actuels, plus le lien
  source MATLAB vers domaine tiré de la carte.
- `domaines.py` et `index.html` lisent le dictionnaire ; le site reçoit les états
  et leur détail par l'API au lieu de les recalculer.
- `build_db.py` rattache chaque résultat et chaque colonne de fiche à son domaine
  (table `variable` : colonnes `domaine` et `facteur`). Aucune sortie MATLAB ne
  change, donc **aucun rerun**.
- Vérification : états des 20 domaines identiques pour les 207 épaules, pré et
  post, avant et après ; tables de données de la base identiques.

### Phase 2 : le registre trie et sélectionne par facteur

- Liste des épaules : filtre « facteur complet en pré, en post, en pré et post ».
- Variables : onglets par facteur et domaine (aujourd'hui par source MATLAB).
- Projets : chaque projet déclare les facteurs qu'il étudie (un projet peut en
  croiser plusieurs, par exemple posture et SHR) ; tri des projets par facteur.
- Archives : `archive.json` note les facteurs du projet.
- Vérification : exports d'un projet identiques avant et après (mêmes épaules,
  mêmes valeurs), mise en page vérifiée à 1000 et 1600 px.

### Phase 3 : le SHR entre dans le registre (facteur 5)

- Nouveau module `Valeurs\+Modules\SHR.m` (famille SHR) qui reprend le calcul de
  `ExportSHRCurvesFromDatabase` : SHR par épaule, tâche et moment, et la courbe.
  `TPC2_SHR` lit ensuite le registre au lieu de recalculer.
- Rerun de l'étape 2 limité à la nouvelle famille (environ 2 min), les autres
  familles inchangées.
- Vérification : valeurs SHR du registre identiques à celles de l'analyse TPC2
  actuelle sur les 162 patients de la scoping review ; `CompareToReference` sans
  écart sur les autres familles.

### Phase 4 : Solo et Analyses rangés

- `Solo\` reçoit `MAIN_Protocol_01.m`, `userCommands.txt`, `Plot\`, `Tests\` ;
  chemins mis à jour dans `CodeVersion.m`, `MAIN_MULTI.m` et les README.
- `Analyses\` rangé par facteur (`F3_Patient\E02_01_Posture`,
  `F5_SHR\TPC2_SHR`) ; `Controles\` reste à part.
- `Multi\RedCap` : une seule copie des scripts Python (à décider, voir plus bas).
- Vérification : run Multi sans recalcul (empreintes inchangées), une séance Solo
  traitée à l'identique, recette propre.

### Phase 5 : recette pour accueillir une nouvelle donnée

Mode d'emploi dans le README et la page Fonctionnement du registre :

1. **Nouvelle variable d'une source existante** (un champ REDCap, une colonne de
   Session.xlsx) : colonne de fiche dans `fiches.py`, domaine dans
   `facteurs.json`. Rien dans MATLAB.
2. **Nouvelle mesure de mouvement** (EMG traité, force en signal) : module
   `Valeurs\+Modules\<Famille>.m`, source rattachée à son domaine dans
   `facteurs.json`. Seule la nouvelle famille est calculée.
3. **Nouvelle source** (CT et morphologie 3D, questionnaire) : lecteur dans
   `build_db.py`, domaine et facteur dans `facteurs.json`, contrôles de
   cohérence.
4. **Nouveau facteur** : une entrée dans `facteurs.json` ; le graphe, le tableau
   de statut, l'export et les critères de projets le prennent sans autre code.

Vérification : un essai réel de bout en bout (par exemple les valeurs de
morphologie du dossier CT, ou le signal de force) suivi de la recette sans
toucher au reste.

## 4. Garde-fous

- Chaque changement MATLAB : `CompareToReference` contre la référence
  (`D:\PhD\Archives\_REFERENCES`) ou contre le dernier calcul COHORTE, tolérance 0.
- Chaque changement du registre : tables de données de la base comparées avant et
  après, sauvegarde de la base avant.
- Reruns complets annoncés et groupés ; essais sur un sous-ensemble d'abord.
- Commits par phase ; tu commites Shoulder_Dev, je commite le registre sur ton
  accord.

## 5. Décisions à prendre

1. Phase 0 : relevé avec l'analyse de dépendances de MATLAB (proposé, graphify
   ne lit pas le MATLAB) ?
2. Nom du dossier Solo : `Solo\` à côté de `Multi\` (proposé) ?
3. Scripts Python REDCap : garder la copie d'OneDrive seule (proposé : cohérent
   avec « pas de Python dans le dépôt ») ou celle du dépôt ?
4. Phase 3 : le SHR entre dans le registre (proposé) ?
5. Ordre : phases 0 à 2 d'abord (registre, sans rerun), puis 3 et 4 groupées
   pour un seul run de vérification ?
