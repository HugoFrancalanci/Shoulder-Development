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
- Livrable : page « Carte du code » du registre (`carte.py`, `/api/carte`), faite
  le 29.11.2026 : graphe relu sur le disque à chaque ouverture (176 nœuds,
  422 liens), disposition en couches ou libre, chemin de chaque facteur, rapport
  (fonctions sans appelant, domaines sans valeur). Elle sert de base au
  dictionnaire.
- Premiers constats : les sept enveloppes `Compute…FromDatabase` de `Valeurs`
  ne sont plus appelées depuis la refonte (sauf la clinique, lue par TPC2) ;
  `InitialiseEmgSignals` et `InitialiseForceSignals` ne sont appelées nulle part ;
  six domaines n'ont qu'un état de disponibilité, sans valeur : Mouvements,
  Électromyographie, Force et les trois domaines du facteur 5.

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
- **Fait le 29.11.2026.** `facteurs.json` (5 facteurs, 20 domaines, 34 sources
  rattachées : 15 groupes de fiche, 10 groupes du tableau de statut, 9 familles du
  pipeline) ; `domaines.py` seul calcul des états et des lignes de détail, servi
  par `/api/etats` ; le site ne calcule plus rien ; table `dictionnaire` écrite
  par `build_db.py` ; la carte du code lit le dictionnaire. Vérifié : 6 210
  couples épaule, domaine et examen identiques au calcul du site (état et lignes)
  et à l'ancien `domaines.py` ; les 31 tables de la base identiques (seule l'heure
  de lecture des sources change). Rattachement des familles du pipeline retenu :
  Clinique, Fonctionnel, Quaternion, Brut, QualiteCourbes et QualiteCoR vers
  Cinématique ; Posture et Thorax vers Posture ; Eligibilite vers Patient.

### Phase 2 : le registre trie et sélectionne par facteur

- Liste des épaules : filtre « facteur complet en pré, en post, en pré et post ».
- Variables : onglets par facteur et domaine (aujourd'hui par source MATLAB).
- Projets : chaque projet déclare les facteurs qu'il étudie (un projet peut en
  croiser plusieurs, par exemple posture et SHR) ; tri des projets par facteur.
- Archives : `archive.json` note les facteurs du projet.
- Vérification : exports d'un projet identiques avant et après (mêmes épaules,
  mêmes valeurs), mise en page vérifiée à 1000 et 1600 px.
- **Fait le 29.11.2026.** Liste des épaules : colonne Facteurs (une case par
  facteur, pré et post réunis) et filtre « Facteur n complet » (en pré, en post,
  en pré et en post quand le facteur a les deux). Dictionnaire des données :
  colonne Domaine et filtre par facteur (sources « Groupe|Colonne » dans
  `facteurs.json` pour le groupe de fiche Patient, partagé par trois domaines).
  Projets : colonne `projet.facteurs`, cases à cocher dans la fiche du projet
  (modifiables même clôturé), cases sur les cartes et tri par facteur ;
  `archive.json` note les facteurs du projet. Vérifié : cohortes des trois
  projets identiques avant et après (épaules et statuts), tables de la base
  identiques (hors `dictionnaire`, `import` et la nouvelle colonne), les 21
  pages du registre sans erreur. Corrigé au passage : la constante `LES_DEUX`,
  retirée par erreur à la phase 1, bloquait la page d'un projet.
  Variables du pipeline par facteur : la page Cohorte (biomécanique) ne montre
  que des familles du domaine Cinématique ; elle se rangera par facteur quand
  d'autres familles existeront (SHR, phase 3).

### Phase 3 : le SHR entre dans le registre (facteur 5)

- Nouveau module `Valeurs\+Modules\SHR.m` (famille SHR) qui reprend le calcul de
  `ExportSHRCurvesFromDatabase` : SHR par épaule, tâche et moment, et la courbe.
  `TPC2_SHR` lit ensuite le registre au lieu de recalculer.
- Rerun de l'étape 2 limité à la nouvelle famille (environ 2 min), les autres
  familles inchangées.
- Vérification : valeurs SHR du registre identiques à celles de l'analyse TPC2
  actuelle sur les 162 patients de la scoping review ; `CompareToReference` sans
  écart sur les autres familles.

- **Fait le 29.11.2026.** Décision : le registre ne garde que le SHR de
  Robert-Lachaine et al. (2015) ; les familles A, B, C et leurs plages sont des
  analyses propres au projet TPC2 (facteur 5). `Valeurs\+Modules\SHR.m` lit
  `Trial.SHR` calculé à l'étape 1 par `Core\SHR\ComputeSHR.m` (contributions
  articulaires 3D, GH = HT - ST, SHR = GH / ST, polynôme d'ordre 3 entre 30 et
  90 deg) dans le `.mat` complet de l'épaule (`cycles.mat` ne le garde pas ;
  0,8 s par épaule), sur le cycle retenu des autres familles
  (`BestCycle.select`) : `SHR_montee_30_90`, `SHR_descente_30_90`, `Cycle`,
  flexion et abduction, PRE et POST. Les outils de calcul des familles A, B, C
  sont sortis de `TestSHRFormulas` dans `Analyses\F5_SHR\TPC2_SHR\SHRFormulas.m`
  (même dossier, sorties de `TestSHRFormulas` identiques, 728 sessions,
  `isequaln`). Run COHORTE : 0 épaule à retraiter en étape 1, les 148 453
  valeurs, 42 125 courbes et 27 738 contrôles d'avant identiques, 2 484 valeurs
  SHR en plus (828 lignes). Le registre les rattache à « Calcul du SHR ».

### Phase 4 : Solo et Analyses rangés

- `Solo\` reçoit `MAIN_Protocol_01.m`, `userCommands.txt`, `Plot\`, `Tests\` ;
  chemins mis à jour dans `CodeVersion.m`, `MAIN_MULTI.m` et les README.
- `Analyses\` rangé par facteur (`F3_Patient\E02_01_Posture`,
  `F5_SHR\TPC2_SHR`) ; `Controles\` reste à part.
- `Multi\RedCap` : une seule copie des scripts Python (à décider, voir plus bas).
- Vérification : run Multi sans recalcul (empreintes inchangées), une séance Solo
  traitée à l'identique, recette propre.
- **Fait le 29.11.2026.** `Solo\` : `MAIN_Protocol_01.m`, `Plot\`, `Tests\`.
  `userCommands.txt` reste dans `Protocol01` : ce sont les réglages du
  traitement communs au solo et au multi (centre de rotation), lus par
  `runProtocol01` (étape 1) ; le déplacer aurait changé l'empreinte de l'étape 1
  et relancé le traitement des 207 épaules. `Analyses\F3_Patient\E02_01_Posture`
  et `Analyses\F5_SHR\TPC2_SHR` (MAIN des deux articles : 5 niveaux pour
  retrouver Protocol01) ; `Analyses\Controles` inchangé. `Multi\RedCap` retiré
  du dépôt (corbeille) : les copies d'OneDrive étaient plus récentes ou
  identiques. Vérifié par le run de la phase 3 (0 épaule à retraiter en étape
  1). Non vérifié : une séance traitée par `Solo\MAIN_Protocol_01.m` (interactif,
  à lancer à la main).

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

- **Fait le 29.11.2026.** Recette dans la page Fonctionnement du registre
  (carte « Accueillir une nouvelle donnée », quatre cas et la vérification) et
  dans `Multi/README.md` (nouvelle mesure MATLAB : module sur le modèle de
  `SHR.m`, fichiers à ne pas toucher pour éviter un recalcul complet). Essai réel
  de bout en bout : le module SHR lui-même (nouvelle famille, seule calculée
  ensuite ; un fichier commun ajouté puis retiré de `Valeurs\` a recalculé
  toutes les familles, sans écart).

### EMG : plus tard, sans rien perdre (29.11.2026)

L'EMG (domaine Électromyographie des facteurs 2 et 4) entrera quand son étude
commencera (dans 1 à 2 ans). Rien n'est à faire avant, parce que tout est gardé :

- le signal brut est dans les C3D sources (OneDrive, jamais modifiés, et copie sur
  le SSD avec empreintes SHA-256) ;
- le registre suit déjà la disponibilité EMG de chaque séance (canaux enregistrés
  sur 14, fréquence) dans le tableau de statut ;
- les bornes de chaque cycle (`Trial.Rcycle/Lcycle.range`, en images des
  marqueurs) et `fanalog` sont dans le `.mat` complet de chaque épaule
  (`Projets_epaule\COHORTE` et dépôt du SSD) : l'EMG sera coupé sur les mêmes
  cycles que la cinématique, sans refaire l'étape 1.

Le jour venu (recette de la phase 5, cas 2), sur le modèle du module SHR : module
`Valeurs\+Modules\EMG.m` qui lit l'EMG du C3D, le traite selon les choix de
l'étude (centrage, filtre passe-bande 30 à 450 Hz, enveloppe, normalisation et
détection des activations repris de la toolbox de F. Moissenet : `ProcessEMGSignals`,
`CalibrateEMG`, `OnsetDetection`, `InitialiseEmgSignals` déjà dans `Init`) et le
coupe sur les bornes enregistrées ; famille EMG rattachée au domaine dans
`facteurs.json`. Seule cette famille est calculée, les projets en cours ne
changent pas.

Ne pas l'ajouter maintenant : les réglages du traitement sont des choix de
l'étude EMG (les figer aujourd'hui obligerait à tout refaire), le signal à
1 000 Hz et plus sur 14 canaux grossirait chaque `.mat`, et l'étape 1 devrait être
relancée sur les 207 épaules pour des données qu'aucun projet ne lit encore.

## 4. Garde-fous

- Chaque changement MATLAB : `CompareToReference` contre la référence
  (`D:\PhD\Archives\_REFERENCES`) ou contre le dernier calcul COHORTE, tolérance 0.
- Chaque changement du registre : tables de données de la base comparées avant et
  après, sauvegarde de la base avant.
- Reruns complets annoncés et groupés ; essais sur un sous-ensemble d'abord.
- Commits par phase ; tu commites Shoulder_Dev, je commite le registre sur ton
  accord.

## 5. Décisions (validées le 29.11.2026)

Carte faite dans le registre au format graphe (page « Carte du code ») ; dossier
`Solo\` ; une seule copie des scripts REDCap, celle d'OneDrive ; le SHR entre dans
le registre ; phases 0 à 2 d'abord, puis 3 et 4 groupées.

Questions de départ :

1. Phase 0 : relevé avec l'analyse de dépendances de MATLAB (proposé, graphify
   ne lit pas le MATLAB) ?
2. Nom du dossier Solo : `Solo\` à côté de `Multi\` (proposé) ?
3. Scripts Python REDCap : garder la copie d'OneDrive seule (proposé : cohérent
   avec « pas de Python dans le dépôt ») ou celle du dépôt ?
4. Phase 3 : le SHR entre dans le registre (proposé) ?
5. Ordre : phases 0 à 2 d'abord (registre, sans rerun), puis 3 et 4 groupées
   pour un seul run de vérification ?
