# Refonte du pipeline multi-patients

Plan du 27.11.2026. But : un pipeline qui parle au registre par un seul chemin, qui ne recalcule que ce qui a
changé, et dont l'arborescence suit les étapes du calcul. Les résultats doivent rester identiques au calcul
COHORTE actuel à chaque phase.

## 1. État actuel (mesuré le 27.11.2026)

- **Traitement** (première partie de `MAIN_MULTI_Protocol_01.m`) : `runProtocol01` par séance, `parfor` par paquets,
  un `.mat` par épaule dans `Projets_epaule\COHORTE\Patients\<n°>_<ID>_<côté>\`. Dernier run : 207 épaules en 49,6 min.
  Toutes les épaules sont refaites à chaque run (la reprise ne sert qu'après une interruption).
- **Valeurs** (sections suivantes du MAIN) : 9 fonctions `Compute*FromDatabase` (Clinique, Fonctionnel, Brut,
  Quaternion, Posture, QualiteCoR, QualiteCourbes, ControleCourbes, Eligibilite) relisent chacune toute la base, soit
  23,1 Go de `.mat` (207 fichiers, environ 110 Mo chacun) : environ 200 Go de lecture pour un calcul complet.
  `CachedCompute` évite la relecture tant qu'aucun `.mat` n'a changé, mais une seule épaule modifiée invalide tous
  les caches, et toutes les épaules sont recalculées.
- **Copies des sources** : `PRE\` et `POST\` de chaque épaule gardent une copie des C3D et de Session.xlsx
  (`CopySessionInputs`), environ 31 Go sur les 54 Go de COHORTE. Inutiles depuis les archives (empreintes SHA-256
  des sources dans le manifeste).
- **Vers le registre, deux chemins** :
  1. l'export `Valeurs\Registre\` (`resultats.csv`, `courbes.csv`, `run.json`, `ExportRegistre.m`) ;
  2. des Excels relus par `build_db.py` : `DataAvailability_Summary`, `CoRQuality_Summary`, `Posture_Summary`
     (feuilles Posture et Thorax_Flexion_Signed), `ContralateralEligibility_Summary`,
     `FunctionalContributions_Summary` (feuilles asymptomatiques). `PatientInfos_Summary` est écrit mais pas relu :
     le registre refait âge, taille, masse et EVA depuis Session.xlsx avec la même règle.
  Une même valeur peut donc exister sous deux formes, et chaque changement doit être fait deux fois.
- **Depuis le registre** : la liste des épaules (`/api/matlab/patient_selection`). `AsymptomaticSelection` reste
  écrite en dur dans `userCommands_Multi.m` et relue par le registre.
- **Analyses d'articles dans le MAIN** : E02_01 (corrélations, thorax, analyses secondaires, figures, illustrations)
  et SHR (formules) sont des sections du même script, et leurs fonctions sont mêlées à celles du calcul dans
  `Multi\Core\` (30 fichiers).

## 2. Principes

1. **Une épaule est l'unité de calcul.** Chaque étape lit et écrit une épaule à la fois : chargement unique de son
   `.mat`, calcul en parallèle, recalcul limité aux épaules concernées.
2. **Un seul chemin vers le registre.** MATLAB écrit des tables longues dans un seul dossier ; le registre ne lit plus
   aucun Excel du pipeline. Les Excels lisibles (Summary) deviennent des exports du registre.
3. **Le registre fait foi pour les listes** : épaules du projet, épaules asymptomatiques, séances retenues.
4. **Recalcul sur changement.** Chaque épaule garde l'état de son calcul (empreintes des sources, version du code
   de chaque étape) ; une étape n'est refaite que si une de ses entrées a changé.
5. **Les analyses d'articles sont hors du pipeline.** Elles lisent les fichiers du registre (déjà le cas avec
   `ReadPostureSheet.m` et `TestSHRFormulas.m`) et n'ont plus besoin des `.mat`.
6. **Le pipeline solo reste intact.** `MAIN_Protocol_01.m`, `Core\`, `Init\`, `IO\`, `Plot\` ne changent pas de place ;
   `Init\InitialiseForceSignals.m` (Florent) n'est pas touché.

## 3. Arborescence cible

### Code (`Shoulder_Dev\1-Processing\Protocol01\`)

```
Protocol01\
  MAIN_Protocol_01.m            pipeline solo (inchangé)
  Core\  Init\  IO\  Plot\      traitement d'une séance, partagé solo et multi (inchangé)
  Tests\                        tests du traitement d'une séance (inchangé)
  Multi\
    MAIN_MULTI.m                orchestration courte : 1 Traitement, 2 Valeurs, 3 Registre
    userCommands_Multi.m        chemins et options seulement (plus de listes de patients en dur)
    README.md
    Traitement\                 étape 1 : séances d'une épaule -> epaule.mat + cycles.mat
      ProcessShoulder.m         une épaule : PRE et POST par runProtocol01, epaule.mat, cycles.mat, infos, disponibilité
      runProtocol01.m
      FilterTrialForDatabase.m
      StripBtkFromTrial.m
      ComputePatientInfos.m
      ComputeDataAvailability.m
    Valeurs\                    étape 2 : cycles.mat -> valeurs et courbes de cette épaule
      ComputeShoulderValues.m   charge cycles.mat une fois, appelle chaque module, renvoie des tables longues
      BestCycle.m               choix du cycle (inchangé)
      Orientation.m             convention de signe (inchangée)
      Modules\                  un fichier par famille, version « une épaule » des Compute*FromDatabase
        Clinique.m  Fonctionnel.m  Brut.m  Quaternion.m  Posture.m
        QualiteCoR.m  QualiteCourbes.m  ControleCourbes.m  Eligibilite.m
    Registre\                   étape 3 : échange avec le registre
      ReadShoulderList.m        épaules, séances, épaules asymptomatiques (API du registre)
      ShoulderState.m           état de calcul d'une épaule (etat.json) : faut-il refaire l'étape 1 ou 2 ?
      CodeVersion.m             empreinte du code de chaque étape (fichiers qu'elle utilise) et commit git
      ExportRegistre.m          assemble les tables des épaules, écrit le dossier Registre, prévient le registre
      WriteProjectSummary.m     projet.json (recette du traitement)
    Outils\
      EnsureShortDataPath.m     lecteur virtuel pour les chemins longs
      ReadPostureSheet.m        lecture des fichiers de sortie du registre par les analyses
    Analyses\                   hors pipeline : lisent les fichiers du registre
      E02_01_Posture\           MAIN_E02_01.m, CorrelatePostureROM, AnalyseThoraxContribution,
                                PostureSecondaryAnalyses, InclinationClassification, AsymptomaticComparison,
                                PlotArticleFigures, PlotMeasureIllustrations, PlotMeanCurves, PostureUtils
      TPC2_SHR\                 MAIN_TPC2.m, TestSHRFormulas
      Controles\                CheckCurves (figures de contrôle des courbes)
    Tests\
      CompareToReference.m      compare valeurs et courbes à une référence figée (tolérance, rapport des écarts)
```

Les fonctions retirées : `CachedCompute.m` (remplacé par l'état par épaule), `CopySessionInputs.m` (les archives
identifient les sources), `ExportDataAvailability.m` et `ExportPatientInfos.m` (Excels faits par le registre),
`ExportSHRCurvesFromDatabase.m` (contrôle ponctuel, à garder dans `Analyses\TPC2_SHR\` s'il sert encore).

### Dossier de travail (`Desktop\Projets_epaule\COHORTE\`)

```
COHORTE\
  projet.json                   recette du traitement (commit, MATLAB, centre de rotation, replis Rab)
  Epaules\
    <n°>_<ID>_<côté>\
      epaule.mat                étape 1 : essais filtrés PRE et POST complets (sans copie des C3D), gardés pour de
                                futurs projets (marqueurs, EMG, force)
      cycles.mat                étape 1 : extrait d'epaule.mat lu par l'étape 2 (cycles Euler et QuatAngle,
                                PostureSummary, Session, Patient, Pathology), environ 2,4 Mo
      valeurs.mat               étape 2 : tables longues de cette épaule (valeurs, courbes, contrôles)
      etat.json                 empreintes des sources, version du code des étapes 1 et 2, dates, erreurs
  Registre\
    resultats.csv               toutes les valeurs, format long (source, tâche, examen, variable, valeur)
    courbes.csv                 toutes les courbes du cycle retenu (101 points)
    controles.csv               disponibilité, qualité SCoRE, contrôles des courbes, éligibilité
    run.json                    recette des valeurs (commit, MATLAB, épaules recalculées ou reprises)
```

Les épaules asymptomatiques sont des entrées de la liste du registre, rattachées à leur épaule opérée (même patient,
autre côté) : leurs valeurs sont calculées par la même étape 2, sans fonctions « Asym » séparées.

## 4. Recalcul sur changement

`etat.json` de chaque épaule garde :

- **sources** : taille et date de chaque C3D de Processed, de Session.xlsx et du `.mat` des bornes des cycles (rapide) ;
  l'empreinte SHA-256 reste réservée aux archives ;
- **étape 1** : version du code (empreinte des fichiers de `Core\`, `Init\`, `IO\`, `Traitement\` et des réglages du
  centre de rotation), date, erreurs ;
- **étape 2** : version du code (fichiers de `Valeurs\`), empreinte de `cycles.mat`, date.

Règle : l'étape 1 est refaite si les sources ou son code ont changé ; l'étape 2 si l'étape 1 a été refaite ou si son
code a changé. Un changement dans `Modules\Posture.m` ne refait donc que l'étape 2, et seulement la famille Posture si
chaque module a sa propre version dans `valeurs.mat`. `RecomputeAll = true` force tout. Le run affiche avant de
commencer ce qu'il va refaire (nombre d'épaules par étape et raison) : la règle « annoncer ce qui sera recalculé »
devient automatique.

## 5. Côté registre

- `/api/matlab/patient_selection` renvoie aussi les épaules asymptomatiques et la séance retenue de chacune ;
  `AsymptomaticSelection` quitte `userCommands_Multi.m` pour une table du registre.
- `build_db.py` lit seulement `COHORTE\Registre\` (`resultats.csv`, `courbes.csv`, `controles.csv`, `run.json`) ;
  les lecteurs d'Excels du pipeline sont retirés, les sources « posture », « éligibilité », « contributions » du
  catalogue deviennent des parties de « Résultats biomécaniques ».
- Page Export : les Excels Summary (mêmes feuilles qu'aujourd'hui) générés à la demande depuis la base.
- `methodes.py` : fonctions et fichiers renommés (champ « fonction » du dictionnaire des variables).

## 6. Phases

Chaque phase se termine par une comparaison à la référence, sur un sous-ensemble d'épaules (`EPAULE_LIGNES`) puis sur
toutes, et par un commit (fait par l'utilisateur). Aucune relance complète sans accord.

0. **Mesure et référence.** Temps de chaque section du MAIN actuel (lecture de la base contre calcul), sur un
   sous-ensemble. Copie figée des sorties actuelles (`Valeurs\` et `Valeurs\Registre\`) comme référence ; écriture de
   `Tests\CompareToReference.m`.
1. **Rangement.** Nouvelle arborescence, fichiers déplacés et chemins (`addpath`) mis à jour, analyses d'articles
   sorties dans `Analyses\`, aucun calcul modifié. Contrôle : sorties identiques.
2. **Valeurs par épaule.** `ComputeShoulderValues` et les modules (le code des `Compute*FromDatabase`, réduit à une
   épaule), parallèle par épaule. Contrôle : valeurs et courbes identiques, temps mesuré.
3. **Un seul chemin vers le registre.** `controles.csv` et tables longues ; `build_db.py` les lit ; Excels Summary
   faits par le registre. Contrôle : la base du registre est identique avant et après (toutes les valeurs, toutes
   les épaules).
4. **Recalcul sur changement.** `etat.json`, `ShoulderState`, `CodeVersion` ; plus de copies des C3D (environ 31 Go
   libérés) ; épaules asymptomatiques fournies par le registre. Contrôle : un run sans changement ne refait rien, un
   changement d'un module ne refait que l'étape 2.
5. **Relance complète** avec du code commité : nouveau calcul COHORTE de référence, recette complète, archives
   d'E02_01 et de TPC2 si besoin (sans clôture), `methodes.py`, README et CLAUDE.md à jour.

## 7. Décisions (prises le 27.11.2026)

1. Les épaules asymptomatiques deviennent des entrées de la liste du registre.
2. `AsymptomaticSelection` est déplacée dans le registre.
3. Les Excels Summary sont générés par le registre à la demande.
4. Les copies des C3D dans COHORTE sont supprimées à la phase 4, les archives suffisant à identifier les sources.
5. Les noms des nouvelles fonctions sont en anglais comme le code existant (`ProcessShoulder`, `ComputeShoulderValues`),
   les commentaires en français.
6. Deux fichiers par épaule : `epaule.mat` complet, sortie de l'étape 1 comme aujourd'hui (rien n'est perdu pour de
   futurs projets : marqueurs, EMG, force), et `cycles.mat` à côté, seul fichier lu par l'étape 2 : `task`, les
   cycles `Joint(·).Euler` et `Joint(·).QuatAngle` (rcycle, lcycle), `Joint(11).PostureSummary`, et `Session`,
   `Patient`, `Pathology`, `Date`. Mesure de la phase 0 : 2,4 Mo au lieu de 77 à 110 Mo, lecture en 0,04 s au lieu de
   0,5 s, valeurs identiques sur 5 épaules (la posture est déjà résumée au traitement, l'étape 2 ne relit pas les
   premières images des essais). Mis en place à la phase 2.

## 8. Phase 0 (27.11.2026)

- Référence figée : `Desktop\Projets_epaule\_REFERENCES\COHORTE_Valeurs_20261126_03d6dcf\` (lecture seule,
  `MANIFEST.txt` avec dates, commits et empreintes SHA-256). Refonte terminée : déplacée le 29.11.2026 sur le SSD,
  `D:\PhD\Archives\_REFERENCES\` (avec `outils_controle`).
- Comparateur : `Tests\CompareToReference.m`. Sur un sous-ensemble d'épaules, exclure `QualiteCourbes`
  (`Exclure = {'QualiteCourbes', 'QualiteCourbesAsym', 'CurveQuality_Summary.xlsx'}`) : ses mesures sont relatives à
  la courbe moyenne des épaules du run.
- Temps : les valeurs prennent 35 à 40 min pour 207 épaules, dont 85 à 90 % de relecture des `.mat` (environ 1 s par
  fichier, 9 fois) ; le traitement prend 49,6 min, dont environ 80 % dans `runProtocol01`.
- À traiter : `QualiteCourbes` dépend de toute la cohorte (étape de cohorte après les épaules, phase 2) ; la colonne
  Numéro de `PatientInfos_Summary.xlsx` est le rang de la ligne, pas le numéro du registre.

## 9. Phase 1 (27.11.2026)

- `Core\` et `IO\` du multi répartis dans `Traitement\` (8 fichiers), `Valeurs\` (11, dont les `Compute*FromDatabase`
  en attendant les modules de la phase 2), `Registre\` (2), `Outils\` (3), `Analyses\E02_01_Posture\` (9),
  `Analyses\TPC2_SHR\` (2) et `Analyses\Controles\` (`CheckCurvesFromDatabase`, encore appelé par la section 2 du
  MAIN tant qu'il relit les `.mat`). Noms des fonctions inchangés.
- `MAIN_MULTI_Protocol_01.m` devient `MAIN_MULTI.m` (sections 1 Traitement, 2 Valeurs, 3 Registre, fonctions locales
  à la fin, chemins par `addMultiPaths`) ; les sections d'articles deviennent `Analyses\E02_01_Posture\MAIN_E02_01.m`
  et `Analyses\TPC2_SHR\MAIN_TPC2.m`, sans changement.
- Seules lignes de code modifiées hors MAIN : le nom du MAIN dans les messages d'erreur ; ailleurs, commentaires et
  README.
- Contrôle (5 épaules, n° 1, 2, 3, 8, 11) : `MAIN_MULTI.m` complet contre le run de la phase 0, tolérance 0, aucun
  écart (resultats.csv, courbes.csv, 9 Excels, `.mat` des épaules identiques par `isequaln`) ; contre la référence,
  QualiteCourbes exclue, seuls écarts les lignes de PatientInfos (colonne Numéro, voir phase 0) ; dépendances de
  chaque MAIN toutes dans ses dossiers (`requiredFilesAndProducts`). `MAIN_E02_01` et `MAIN_TPC2` n'ont pas été lancés
  (ils écrivent dans les dossiers des articles).
- Restent à la phase 5 : les chemins `Multi/Core/...` cités dans les textes du registre (`methodes.py`,
  `data_posture.py`, `shr_curves.py`, `index.html`, README) et dans `Init\InitialiseForceSignals.m` (non touché).

## 10. Phase 2 (27.11.2026)

- Modules par épaule : `Valeurs\+Modules\` (paquet, pour éviter le conflit de `Quaternion.m` avec la classe
  `quaternion` de MATLAB sous Windows), un module par source du registre (`Clinique`, `Fonctionnel`, `Brut`,
  `Quaternion`, `Posture`, `QualiteCoR`, `QualiteCourbes`, `Eligibilite`), chacun avec `epaule(D, ...)` (corps de
  l'ancienne boucle sur la base, recopié sans changement) et `cohorte(P, ...)` (calculs de cohorte, Excel, figures).
  `ComputeShoulderValues` lit `cycles.mat` une fois et appelle les 8 modules ; `MergeParts` concatène les parties
  des épaules (mêmes lignes, même ordre des lignes et des champs que l'ancienne boucle). Les `Compute*FromDatabase`
  restent comme enveloppes, même signature (analyses, fenêtre de commande).
- `cycles.mat` à côté du `.mat` complet (décision 6) : `Traitement\ExtractCycles.m`, écrit par la section 1 ;
  `WriteCyclesFile` pour les `.mat` existants (COHORTE : 207 `cycles.mat` écrits une fois, 3,4 min) ;
  `Valeurs\ShoulderFiles.m` remplace les copies de `discoverDatabaseFiles` (y compris dans `CheckCurvesFromDatabase`
  et `PlotMeanCurvesFromDatabase`).
- `ControleCourbes` (`CheckCurvesFromDatabase`) reste une analyse de cohorte appelée par la section 2 (épaules de
  `PostureDataFile`), sur les `cycles.mat`.
- Contrôle : MAIN complet sur 5 épaules contre la phase 1, tolérance 0, aucun écart (valeurs, courbes, 9 Excels) ;
  `.mat` complets identiques, `cycles.mat` = `ExtractCycles(.mat)` ; enveloppes = chemin du MAIN (isequaln) pour les
  8 familles. Sections 2 et 3 sur les 207 épaules de COHORTE (sorties dans un dossier d'essai) contre la référence :
  aucun écart sur 138 773 valeurs, 42 125 courbes et les 7 Excels de valeurs, `QualiteCourbes` comprise.
- Temps (207 épaules) : valeurs par épaule 15,9 s en série, 4,7 s avec 5 workers ; sections 2 et 3 complètes 2,1 min
  (figures et export compris), contre 35 à 40 min avant.

## 11. Phase 3 (27.11.2026, préparée et contrôlée ; déployée, voir 12)

- MATLAB : `controles.csv` (disponibilité des données, `Traitement\DataAvailabilityTable.m` commun avec l'Excel),
  sources `Thorax` et `ThoraxAsym` dans `resultats.csv` (`Registre\ThoraxRows.m`, 15 chiffres significatifs comme
  la lecture de l'Excel), disponibilité de chaque épaule gardée dans son `cycles.mat` par la section 1
  (`Registre\ReadShoulderSummaries.m` à l'export ; `Outils\ImportStep1Summaries.m` l'a reprise une fois de
  `progress.mat` pour les 207 épaules de COHORTE).
- Registre (prêt, hors du dépôt : `Desktop\Projets_epaule\_INSTANTANES\Phase3_registre\`) : `build_db.py` ne lit plus
  que le dossier Registre (disponibilité depuis `controles.csv`, flags SCoRE depuis la source QualiteCoR, thorax et
  épaules asymptomatiques depuis `resultats.csv`, plus de repli sur les Excels) ; catalogue des sources (disponibilité
  et résultats biomécaniques seulement), dictionnaire, `fiches.py`, `methodes.py` (modules) et surveillance des
  sources de `serve.py` à jour.
- Contrôle sur les 207 épaules (copies isolées du registre et de sa base) : `controles.csv` redonne exactement la
  grille de `DataAvailability_Summary.xlsx` de la référence (67 colonnes, 414 lignes, aucun écart) ; base du registre
  avant et après identique sur toutes les tables de données (resultat 148 453 lignes dont le thorax, courbe 42 125,
  disponibilite 47 339, fiche 27 637, mesure, anomalie, projets, instantanés). Écarts attendus seulement : textes du
  dictionnaire (69) et des colonnes de fiche (12), catalogue des sources (10 -> 6), imports, une ligne d'historique.
- Pas fait : déploiement (copie des 4 fichiers du registre, puis sections 2 et 3 sur COHORTE, puis relance du
  serveur : refusés à Claude, à faire par l'utilisateur, procédure dans l'instantané) ; Excels Summary générés par le
  registre (décision 3) : MATLAB les écrit toujours, le registre ne les lit plus ; `data_posture.py` (générateur en
  ligne de commande) lit encore les Excels.

## 12. Phase 3 déployée, phase 4 (27.11.2026)

- Phase 3 déployée (accord de l'utilisateur) : 4 fichiers du registre, sections 2 et 3 sur COHORTE, serveur relancé.
  Base du registre avant et après : aucune différence dans les tables de données (resultat 148 453, courbe 42 125,
  disponibilite 47 339, variable 63, fiche, mesure, anomalie, projets). Incident corrigé pendant le déploiement :
  l'ancien serveur a lancé une mise à jour quand MATLAB a réécrit les Excels, avant que `controles.csv` soit écrit ;
  la disponibilité vide a réduit le référentiel des variables (63 -> 11). `build_db.py` s'arrête désormais, base
  inchangée, si `controles.csv` manque ou si les fichiers du dossier Registre ne correspondent pas aux comptes de
  `run.json` (export en cours) ; base remise depuis la sauvegarde d'avant le déploiement, puis mise à jour relancée.
- Phase 4 : `etat.json` par épaule (`Registre\ShoulderState.m`), version du code par étape et par module sans les
  commentaires (`Registre\CodeVersion.m`), `valeurs.mat` par épaule (`Valeurs\UpdateShoulderValues.m`) ; section 1 ne
  retraite que les épaules dont les sources ou le code de l'étape 1 ont changé, section 2 ne recalcule que les familles
  concernées ; annonce avant le calcul ; `RecomputeAll` (ou `RECALCUL_TOUT=1`) refait tout. Plus de copie des C3D
  (`CopySessionInputs.m` retiré), plus de `progress.mat` ni de `CachedCompute.m`. Excels PatientInfos et
  DataAvailability sur toutes les épaules du projet.
- Contrôle (5 épaules) : run A (projet neuf) identique à la phase 3, tolérance 0, `.mat` identiques ; run B (sans
  changement) : rien refait, section 1 en 15 s au lieu de 90, sorties identiques ; run C (code de l'étape 1 changé pour
  une épaule, une source changée pour une autre, module Posture changé pour toutes) : étape 1 refaite pour ces deux
  épaules seulement, étape 2 complète pour elles et Posture seule pour les trois autres, sorties identiques.
- Pas fait dans la phase 4 :
  - épaules asymptomatiques fournies par le registre (décisions 1 et 2) : demande une table et une page d'édition dans
    le registre, et des modules sans parties « Asym » ; `AsymptomaticSelection` reste dans `userCommands_Multi.m` ;
  - COHORTE n'a pas encore d'`etat.json` : son prochain run de la section 1 retraite les 207 épaules (raison « pas
    d'état »), c'est la relance complète de la phase 5.
- Copies `PRE\` et `POST\` des 207 épaules de COHORTE supprimées le 27.11.2026 avec l'accord de l'utilisateur (414 dossiers,
  5 592 C3D et 414 Session.xlsx, 32,4 Go ; les originaux restent dans le dossier Data sur OneDrive). COHORTE : 22,2 Go.

## 13. Phase 5, relance complète (28.11.2026)

- Premier run (commit 6949d55, `RECALCUL_TOUT=1`, 36,8 min) : registre arrêté, donc liste de `userCommands_Multi.m`
  (206 épaules, n°207 non retraitée). Valeurs et courbes identiques au run précédent, tolérance 0 (148 453 valeurs,
  42 125 courbes) ; seuls écarts, 35 cellules Date de la disponibilité (date de la liste du fichier au lieu de celle du
  registre). Recette notée « code modifié » : deux fichiers non suivis ajoutés pendant le run.
- Décision du 28.11.2026 : aucun `.mat` ne garde le nom, le prénom ni la date de naissance du patient (le fichier du
  tuteur et le registre font le lien). `Outils\AnonymiseShoulder.m` : `Patient.lastname` et `firstname` vidés (champs
  gardés), `Patient.dob` remplacée par `Patient.age` (âge à l'examen, même calcul que l'étape 2), initiales de
  `InfosPatient.ID` vidées, nom et prénom remplacés par ANONYME dans tout texte (chemins). Section 1 : les deux `.mat`
  sont anonymisés avant l'écriture, `etat.json` note la date (`anonyme`) ; `Outils\AnonymiseShoulderFiles.m` le fait
  sur place pour des `.mat` plus anciens. `Modules\Eligibilite.m` lit `Patient.age` quand la date de naissance manque.
  `EPAULE_SANS_REGISTRE=1` : essai sur la liste du fichier, même pour un projet d'essai.
- Contrôle (5 épaules, n° 1, 2, 3, 8, 11, projet d'essai) : sorties identiques à COHORTE, tolérance 0 (QualiteCourbes
  exclue), âges de l'éligibilité compris ; aucun nom dans les textes des `.mat` anonymes (recherche témoin sur l'original :
  noms trouvés).
- Sens de GH et ST de `TestSHRFormulas` (sens majoritaire repos vers pic, par tâche et par côté) recalculé sur les 207
  épaules : identique à `Orientation.Sens` (GH +1 en flexion, −1 en abduction ; ST −1).
- Archives du registre : `cycles.mat` et `etat.json` des épaules retenues dans l'archive, `.mat` complets déposés sur le
  SSD une fois par contenu, copie de l'archive sur le SSD (config.json `ssd`) ; rien n'est copié sans date `anonyme`.
- Second run (commit 6da4acb, registre allumé, `RECALCUL_TOUT=1`, 41 min) : 207 épaules, `.mat` anonymes, recette
  propre. Une seule différence avec la sortie d'avant la phase 5 : un texte d'éligibilité où « de » était devenu
  ANONYME (particule d'un nom). Corrections d'`AnonymiseShoulder.m` :
  - particules et mots de moins de 3 lettres jamais remplacés seuls (13 épaules retraitées) ;
  - segment du dossier du patient dans les chemins (« NOM Prénom_<ID> » du dossier Data, dont l'orthographe diffère
    parfois de Session.xlsx) remplacé en entier par `ANONYME_<ID>` : appliqué sur place aux 207 épaules
    (`AnonymiseShoulderFiles`, qui enregistre seulement si quelque chose change), puis étape 2 recalculée ;
  - mot entier écrit en plages de lettres (`\p{L}` inconnu de MATLAB : « Omarthrose » devenait « OmarthANONYME ») :
    2 épaules retraitées.
- Contrôle final : sorties identiques à celles d'avant la phase 5 (148 453 valeurs, 42 125 courbes, 27 738 contrôles,
  tolérance 0) ; base du registre identique sur toutes les tables de données ; 414 `.mat` relus : aucun nom ni prénom
  (liste du registre), 414 dossiers du patient remplacés, aucun mot courant abîmé.
- Commit 54135a1 des corrections, puis run sans changement : recette propre (projet.json et run.json au commit
  54135a1, aucun code modifié), sorties identiques.

## 14. Fin de la transition (28.11.2026, soir)

- Archives E02_01 (189 épaules, 5 853 sources) et TPC2_SHR (182 épaules, 5 638 sources) faites sans clôture, recette
  complète ; `cycles.mat` des épaules dans chaque archive, `.mat` complets déposés sur le SSD (189 fichiers, 19,6 Go,
  ceux de TPC2 déjà présents), copie de chaque archive sur le SSD.
- Décisions 1 et 2 : épaules asymptomatiques tenues dans le registre (table `selection_asympto`, créée une fois depuis
  `AsymptomaticSelection`, page Exports pour le pipeline), lues par `userCommands_Multi.m`
  (`/api/matlab/asymptomatic_selection`) ; la liste du fichier ne sert que si le registre ne répond pas. Contrôle :
  liste identique au fichier, base du registre identique, run sans recalcul (empreinte des options inchangée), sorties
  identiques ; ajout et retrait testés sur la page.
- Décision 3 : Excels Summary générés par le registre depuis sa base (carte « Résultats du pipeline en Excel » de la
  page Export, 7 classeurs, 9 615 valeurs recoupées avec `resultats.csv` sans écart). MATLAB les écrit encore dans
  `COHORTE\Valeurs` (copiés dans les archives) ; les retirer de MATLAB reste possible plus tard.
- `data_posture.py` et `shr_curves.py` (registre) rangés dans `anciens/` : plus appelés, fichiers de sortie des projets.
- Sources : copie du dossier Data d'OneDrive sur le SSD (`D:\PhD\Sources`), en deux passes (fichiers locaux par
  robocopy, puis fichiers en ligne seulement par `copie_en_ligne.ps1`, qui les remet en ligne seulement après copie) ;
  contrôle à la demande sur la page Archivage (`/api/copie_sources`).
