# Pipeline multi-patients

Traite une liste de patients/côtés définie à l'avance et exporte un rapport
Excel, en réutilisant le traitement du protocole solo (`MAIN_Protocol_01.m`)
sans jamais écrire dans les données patients (lecture seule).

## Fichiers

Arborescence de la refonte (`PLAN_REFONTE.md`, phase 1 du 27.11.2026 : fichiers
rangés par étape du calcul, aucun calcul modifié).

- **`MAIN_MULTI.m`** — script du pipeline, une section par étape :
  1. **Traitement** : épaules par paquets de `BatchSize` (voir
     `userCommands_Multi.m`), chaque paquet en parallèle (`parfor`, une épaule
     par worker), `runProtocol01()` par séance (relit les C3D, c'est l'étape
     lente), un `.mat` par épaule (`Trial` sans `.btk` + `Patient`/`Session`/
     `Pathology`), `PatientInfos`/`DataAvailability` en Excel. Chaque `.mat` est
     écrit en **un seul bloc** (`save(...,'-v7.3','-nocompression')`) une fois
     son paquet traité : les écritures partielles dans un struct array imbriqué
     stocké en `-v7.3`/HDF5 ont un coût fixe par appel (mesuré ~25x plus lent).
     **Recalcul sur changement** (phase 4) : seules les épaules dont les sources
     (C3D de `Processed\`, `Session.xlsx`, bornes des cycles) ou le code de
     l'étape 1 ont changé depuis leur `etat.json` sont retraitées, annoncées avant
     le calcul ; un run interrompu reprend aux épaules sans état à jour.
     `PatientInfos_Summary.xlsx` et `DataAvailability_Summary.xlsx` couvrent
     toutes les épaules du projet (gardées dans leur `cycles.mat`).
  2. **Valeurs** : chaque `cycles.mat` est lu une fois et passé aux modules de
     `Valeurs/+Modules` (`ComputeShoulderValues`, en parallèle si un pool est
     ouvert), puis chaque module fait les sorties de la cohorte (Excel, figures).
     207 épaules : 16 s par épaule en série (4,7 s avec 5 workers), 2,1 min avec
     les figures et l'export, contre 35 à 40 min avant la phase 2. Chaque famille
     de valeurs est reprise dans `valeurs.mat` de l'épaule tant que son
     `cycles.mat`, les options et la version du module n'ont pas changé
     (`Valeurs/UpdateShoulderValues.m`).
  3. **Registre** : `resultats.csv` (dont les sources `Thorax` et `ThoraxAsym`,
     `Registre/ThoraxRows.m`), `courbes.csv`, `controles.csv` (disponibilité des
     données, même tableau que `DataAvailability_Summary.xlsx` :
     `Traitement/DataAvailabilityTable.m`), `run.json`, notification du site. La
     disponibilité de chaque épaule est gardée par la section 1 dans son
     `cycles.mat` (variables `Disponibilite`, `InfosPatient` ;
     `Outils/ImportStep1Summaries.m` pour un run plus ancien, depuis `progress.mat`).
     Ces fichiers doivent aller avec la version du registre qui ne lit plus les
     Excels (phase 3 de `PLAN_REFONTE.md`) : avec l'ancienne, le thorax serait
     compté deux fois (Excel et `resultats.csv`).
- **`userCommands_Multi.m`** — chemins et options du run, liste des épaules
  (`PatientSelection`, lue sur le registre s'il répond) et épaules
  asymptomatiques (`AsymptomaticSelection`), `RecomputeAll` (tout refaire, ou
  variable d'environnement `RECALCUL_TOUT=1`). Jamais touché par le script.
- **`Traitement/`** — étape 1 : `runProtocol01.m` (version « fonction » de
  `MAIN_Protocol_01.m`, moteur de calcul du multi, voir plus bas),
  `FilterTrialForDatabase.m`, `StripBtkFromTrial.m` (retire `.btk`, handle BTK
  non réutilisable), `ComputePatientInfos.m`, `ComputeDataAvailability.m`,
  `ExportPatientInfos.m`, `ExportDataAvailability.m`, `DataAvailabilityTable.m`,
  `ExtractCycles.m` et `WriteCyclesFile.m` (`cycles.mat`, voir plus bas).
  Plus de copie des C3D dans le projet (`CopySessionInputs.m` retiré à la phase 4).
- **`Valeurs/`** — étape 2 : `BestCycle.m` (cycle retenu), `Orientation.m`
  (signe des courbes), `ComputeShoulderValues.m` (une épaule, tous les modules),
  `ShoulderFiles.m` (fichier lu par épaule : `cycles.mat`, sinon le `.mat`
  complet), `LoadShoulders.m`, `MergeParts.m` (concaténation des parties des
  épaules, mêmes lignes et même ordre que l'ancienne boucle sur la base) et le
  paquet **`+Modules`**, un module par source du registre : `Clinique`,
  `Fonctionnel`, `Brut`, `Quaternion`, `Posture`, `QualiteCoR`,
  `QualiteCourbes`, `Eligibilite`. Chaque module a deux méthodes :
  `Modules.<Source>.epaule(D, ...)` (lignes d'une épaule, corps de l'ancienne
  boucle) et `Modules.<Source>.cohorte(P, ...)` (calculs de cohorte comme les
  scores de `QualiteCourbes` relatifs à la courbe moyenne, Excel, figures).
  Les fonctions `Compute...FromDatabase.m` restent, avec la même signature,
  pour un appel seul sur toute la base (fenêtre de commande, analyses), ex.
  `ComputeClinicalContributionsFromDatabase(DatabaseFile, OutputFile, ResultsFolder)`.
  `UpdateShoulderValues.m` : recalcul sur changement d'une épaule (phase 4,
  remplace `CachedCompute.m`).
- **`Registre/`** — étape 3 et état de calcul : `ExportRegistre.m`,
  `WriteProjectSummary.m`, `ThoraxRows.m`, `ReadShoulderSummaries.m`,
  `ShoulderState.m` (`etat.json` d'une épaule, règles de recalcul),
  `CodeVersion.m` (empreinte du code de chaque étape, sans les commentaires).
- **`Outils/`** — `EnsureShortDataPath.m` (lecteur virtuel pour les chemins
  longs), `ReadPostureSheet.m` (lecture de `Data_posture.xlsx`, ancien format ou
  feuille Analyse du registre), `CheckPatientFolderCounts.m`,
  `ImportStep1Summaries.m` (reprise unique de `progress.mat` d'un ancien run).
- **`Analyses/`** — hors du pipeline :
  - `E02_01_Posture/` : `MAIN_E02_01.m` (corrélations, thorax, analyses
    secondaires, inclinaison, courbes moyennes, épaules asymptomatiques,
    illustrations, figures), `CorrelatePostureROM.m`,
    `AnalyseThoraxContribution.m`, `PostureSecondaryAnalyses.m`,
    `InclinationClassification.m`, `AsymptomaticComparison.m`,
    `PlotArticleFigures.m`, `PlotMeasureIllustrations.m`,
    `PlotMeanCurvesFromDatabase.m`, `PostureUtils.m` ;
  - `TPC2_SHR/` : `MAIN_TPC2.m`, `SHRReportingPost.m`, `SHRFormulas.m`,
    `ExportSHRCurvesFromDatabase.m` (contrôle ponctuel depuis les `.mat`) ;
  - `Controles/` : `CheckCurvesFromDatabase.m` (figures de contrôle des
    courbes, `QC_courbes.xlsx`), encore appelé par la section 2 de `MAIN_MULTI.m`
    tant qu'il relit les `.mat`.
- **`Tests/`** — `CompareToReference.m` : compare un dossier `Valeurs\` à une
  référence figée (valeurs, courbes point par point, Excels Summary ; tolérance,
  rapport des écarts). Référence de la refonte :
  `D:\PhD\Archives\_REFERENCES\COHORTE_Valeurs_20261126_03d6dcf\` (SSD, déplacée du Bureau le 29.11.2026).
- **Export REDCap** — scripts Python (Spyder) et notice : une seule copie, sur
  OneDrive (`05_Ressources\02_Database\E02_Classification_rTSA\RedCap\Export`),
  hors dépôt git ; l'ancienne copie `Multi/RedCap/` a été retirée le 29.11.2026
  (PLAN_FACTEURS.md, phase 4).
- **`Analyses/`** — analyses rangées par facteur : `F3_Patient/E02_01_Posture`,
  `F5_SHR/TPC2_SHR`, et `Controles/` (contrôles de la cohorte).

**Accueillir une nouvelle mesure (PLAN_FACTEURS.md, phase 5).** Une mesure
calculée depuis les C3D devient une famille de l'étape 2 :
1. `Valeurs/+Modules/<Famille>.m` sur le modèle de `SHR.m` : `epaule(D, ...)`
   rend une ligne par épaule, tâche et examen (champs `Numero`, `PatientID`,
   `Side`, `Task`, `Condition`, puis les valeurs), `cohorte(P)` les rend toutes
   pour `ExportRegistre` ; le nom du module est la source de `resultats.csv`.
2. Son appel dans `ComputeShoulderValues` (liste et `case`), dans
   `mergeShoulderValues` et la section 2 de `MAIN_MULTI.m` (`RegTables.<Famille>`).
3. Dans le registre, la famille dans les sources « pipeline » de son domaine
   (`Registre_Epaule/facteurs.json`).
Au run suivant, seule la nouvelle famille est calculée (`CodeVersion` : une
empreinte par module) ; ne pas ajouter de fichier à `Valeurs/` hors
`+Modules` sans raison (il recalcule toutes les familles) ni toucher à
`Traitement/`, `Core/`, `Init/`, `IO/` ou `userCommands.txt` (étape 1 relancée
sur toutes les épaules). Une donnée qui ne sort pas des C3D (REDCap, fiche de
séance, nouveau fichier) se lit dans le registre : page Fonctionnement,
« Accueillir une nouvelle donnée ».
- **`Results/`** — sorties des analyses de l'article E02_01
  (`Correlation_Posture_ROM.xlsx`, `Inclination_Classification.xlsx`,
  `Asymptomatic_Comparison.xlsx`, chemins dans `userCommands_Multi.m`). Les
  sorties du pipeline sont dans le dossier du projet (`Projets_epaule\<CODE>\Valeurs\`).

## Stockage par projet (novembre 2026)

`StockageProjet = true` (défaut, `userCommands_Multi.m`) : un dossier par projet
sur le bureau, hors OneDrive, qui devient la référence du projet une fois
terminé. `ProjectsRoot` = `Bureau\Projets_epaule`, `ProjectCode` = code du
projet dans le registre (ou la variable d'environnement `EPAULE_PROJET`) : le
registre renvoie les épaules retenues par ce projet avec leur numéro
(`PatientNumbers`), gardé comme `Numero` et dans les noms de dossiers (trous
possibles). `COHORTE` = toutes les épaules ; un autre code exige le registre
(sinon le run s'arrête). La page du projet dans le registre lit ce dossier :

```
Projets_epaule\<CODE>\
  Patients\<n°>_<ID>_<côté>\   <ID>_<côté>.mat (une base par épaule, essais complets)
                               cycles.mat : extrait lu par les étapes 2 et 3 (environ
                               2,4 Mo), disponibilité et infos de l'épaule
                               valeurs.mat : valeurs de l'épaule (parties des modules)
                               etat.json : sources, version du code et date de
                               chaque étape (Registre/ShoulderState.m)
  Valeurs\                     tous les Excels de sortie du projet
  Valeurs\Controle_courbes\    CheckCurvesFromDatabase (CurveCheckFolder)
  projet.json                  date, commit du code, code modifié non commité,
                               version de MATLAB, réglages du centre de
                               rotation, replis sur Rab, épaules, erreurs
                               (Registre/WriteProjectSummary.m)
  Valeurs\Registre\run.json    export vers le registre : date, commit, code
                               modifié non commité, version de MATLAB
                               (Registre/ExportRegistre.m)
```

Les dossiers `PRE\` et `POST\` (copies des C3D et de `Session.xlsx`) des runs
faits avant la phase 4 ne sont plus écrits ni lus ; `progress.mat` non plus
(gardé pour `ImportStep1Summaries`).

**Archivage (27.11.2026)** : un seul calcul, `COHORTE`, sert tous les projets du
registre ; `projet.json` (traitement C3D vers .mat) et `run.json` (résultats) en
sont la recette, archivée avec chaque projet dans le dossier de son article
(registre, page Archivage). Commiter le code avant le calcul qui servira à
clôturer un projet : une recette avec du code modifié non commité est
incomplète. Un dossier `Projets_epaule\<CODE>` propre à un projet reste possible
mais n'est plus nécessaire.

Les fonctions `...FromDatabase` acceptent le dossier `Patients\` comme
`DatabaseFile`. **`cycles.mat`** (phase 2, décision 6 de `PLAN_REFONTE.md`) :
extrait du `.mat` d'une épaule (`task`, cycles `Euler` et `QuatAngle`,
`PostureSummary`, `Session`, `Patient`, `Pathology`, `Date`), seul fichier lu
par l'étape 2 ; la section 1 écrit les deux fichiers. Pour des `.mat` plus
anciens : `WriteCyclesFile(DatabaseFile)` écrit les `cycles.mat` manquants ou
plus anciens que leur `.mat` (COHORTE : fait le 27.11.2026, 207 épaules en 3,4 min).
`ShoulderFiles` lit le `.mat` complet (avec un avertissement) quand `cycles.mat`
manque ou est plus ancien.
Épaules en attente (09.12.2026) : une épaule dont la séance PRE ou POST n'a pas
encore son `.mat` des bornes des cycles (dossier de la séance, écrit en dernier par
l'opérateur, après les C3D de `Processed\`) est retirée du run (message « En
attente » au début, `seancesNonTraitees` de `MAIN_MULTI.m`) et entre au run qui suit
l'arrivée du `.mat` ; pas de valeurs partielles dans les sorties ni dans le registre.
`EPAULE_LIGNES` (ex. `1:3`) limite le run à quelques lignes de PatientSelection
pour un essai. `StockageProjet = false` : ancien stockage en parties.

## Comment le script accède aux patients

1. `DataFolder` (défini dans `userCommands_Multi.m`, ou choisi via une
   fenêtre si laissé vide) est le dossier racine contenant un sous-dossier
   par patient, nommé `NomFamille_Prénom_ID` (ex: `Mottet_André_97516068`).
2. Pour chaque ligne de `PatientSelection`, le script retrouve le dossier
   patient en cherchant l'**ID** comme sous-chaîne du nom de dossier — pas
   besoin de taper le nom complet.
3. Dans ce dossier patient, chaque sous-dossier de session est nommé
   `YYYYMMDD`. Le script cherche le dossier dont le nom **commence par** la
   valeur donnée dans `PatientSelection` (date complète `'20231003'` ou
   juste l'année `'2023'`) — une colonne pour PRE, une pour POST.
4. Le côté à garder (`R`, `L`, ou `RL` pour les deux ; `1`/`0` acceptés comme
   raccourci Gauche/Droit) filtre les résultats mais pas le calcul : les
   deux côtés sont toujours traités par `runProtocol01`, seul le
   **reporting** est filtré.

Si un dossier ou une session est introuvable, le patient est loggé dans
`ErrorLog` (affiché en fin d'exécution) et le script continue avec le
patient suivant — un patient en erreur ne bloque jamais les autres.

## Lien avec le script solo

- `MAIN_Protocol_01.m` (dans `Protocol01/`) = traitement interactif d'**un**
  patient : ouvre des popups de sélection, affiche les plots, lance les
  validations (TestICS, TestHG), et les résumés console (ExportPostureSummary,
  ExportKinematicsSummary). Pensé pour inspecter les résultats à la main.
- `runProtocol01.m` (dans `Multi/Traitement/`) = **exactement le même calcul cinématique**
  (import session, chargement C3D, `ComputeKinematics`, `ComputeThoraxPosture`,
  `CutCycles`, `ComputeSHR`...) mais encapsulé en fonction
  `[Trial, Patient, Session, Pathology] = runProtocol01(Folder)`, sans popup
  ni plot, pour pouvoir tourner en boucle sans intervention.
- `MAIN_MULTI.m` appelle `runProtocol01()` une fois par
  patient/session, puis extrait les métriques qui l'intéressent depuis le
  `Trial` retourné.

Toute évolution du calcul cinématique lui-même (nouvelle correction, nouveau
joint...) se fait dans les fichiers `Protocol01/Core/` communs aux deux
pipelines — pas besoin de dupliquer entre solo et multi. Les fonctions
propres au reporting multi-patients (Compute*/Export* listées ci-dessus),
elles, vivent dans `Multi/` (Traitement/, Valeurs/, Registre/, Outils/).

**Contrôle du xiphoïde virtuel (SXS), solo et multi.**
`runProtocol01` appelle `DetectSXSCorrection` (`Protocol01/Core/`) une fois
par session : le SXS écrit dans les C3D par la toolbox K-LAB (pointage au
stylet en CALIBRATION3) est comparé à STY05 (pointe du stylet actuel) et à la
pointe de l'ancien stylet (Stylus1) au moment du pointage. S'il est
incohérent (calculé au mauvais instant ou avec le mauvais modèle de stylet,
surtout janvier à juin 2024), `ApplySXSCorrection` le reconstruit frame par
frame dans chaque essai, dans le repère technique du thorax (SJN, SME, TV5,
CV7). Les C3D ne sont pas modifiés ; la décision est affichée en console
(« Contrôle SXS : ... ») et gardée dans `Trial(k).SXSCorrection`. Testé sur
362 sessions : 53 corrigées (47 par STY05, 6 par l'ancien stylet). Même
contrôle dans `MAIN_Protocol_01.m` (solo).

## Cycle retenu : meilleur des 3 cycles (`Multi/Valeurs/BestCycle.m`)

Depuis octobre 2026 (règle validée avec le superviseur), les valeurs ne sont
plus des moyennes des cycles mais sont lues sur **un cycle retenu**, le même
pour toutes les articulations d'une épaule et d'une tâche
(`BestCycle.select`) :

* pic d'un cycle = moyenne de 10 points (sur 101) autour du maximum ;
* cycle non valide : saut > 90° entre deux points consécutifs, ou variation
  > 120° sur 3 points (repliement à ±180° étalé par le rééchantillonnage,
  ajouté le 26.11.2026 : n°59 abduction post, seul cycle de la cohorte
  au-delà de 120°, 99,9 % des cycles sous 91°), ou pic à plus de 20° de la
  médiane des cycles (si au moins 3 cycles) ;
* cycle retenu = cycle valide au pic le plus haut (sinon le plus haut, avec
  alerte) ;
* élévations (ANALYTIC1/2) : cycle choisi sur |HG|, sauts contrôlés sur HG,
  HT, ST et thorax ;
* rotations (ANALYTIC3/4) : cycle choisi sur HT signé dans le sens du
  mouvement (HG en blocage de cardan bras le long du corps), valeur = rotation
  réalisée depuis la position de départ (`BestCycle.rotation`, pic moins
  moyenne des 3 premiers points) ;
* contrôles de forme, en alerte seulement : sens opposé au groupe, courbe
  décalée (départ du cycle retenu au-delà de 90°).

Amplitude = pic lissé moins minimum brut du cycle (le minimum, au bord du
cycle, n'est pas lissé). Le cycle retenu et les alertes sont exportés
(`Cycle_<C>`, `CycleAlert_<C>`) et affichés en console. Utilisé par
`ComputeClinicalContributionsFromDatabase`, `Modules.Fonctionnel`
(valeurs, courbes, correction ST/TX) et `Modules.Posture` (thorax
au pic HG, feuilles `TXflex`/`TXlat`). Restent volontairement sur la moyenne
des cycles : `Modules.Eligibilite` (sélection des
épaules asymptomatiques, inchangée), `Modules.QualiteCourbes` et
`CheckCurvesFromDatabase` (contrôle qualité), et le script solo
(`IO/ExportKinematicsSummary.m`).

## Reporting actuel : contributions cliniques humérothoraciques (GH/ST/TX)

`Multi/Valeurs/ComputeClinicalContributionsFromDatabase.m` recharge `PatientDatabase.mat` et
décompose, pour chaque patient/côté, le range humérothoracique (HT) en
contributions gléno-humérale (GH), scapulo-thoracique (ST) et thoracique
(TX), pour ANALYTIC1, ANALYTIC2 (élévations uniplanaires), ANALYTIC3
(rotation externe) et ANALYTIC4 (rotation interne). Le DOF Euler retenu
dépend de la tâche (le mouvement dominant n'est pas stocké au même
DOF selon le plan : Z/DOF3 = flexion/extension pour ANALYTIC1 sagittal,
X/DOF1 = élévation/abduction pour ANALYTIC2 coronal, Y/DOF2 = rotation
axiale pour ANALYTIC3/4 — voir Protocol01/Core/ComputeKinematics.m et les
commentaires de la fonction locale `ComputeClinicalContributions` en bas
du fichier). ST/TX : DOF fixes pour ANALYTIC1/2 (ST upward rotation X, TX
flexion Z), DOF2 Y pour ANALYTIC3/4 (ST protraction/rétraction, TX rotation
axiale). Même convention que `Modules.Eligibilite`
pour ANALYTIC1/2.
Callable à tout moment depuis la fenêtre de commande, sans repasser par les
C3D ni par `MAIN_MULTI.m`.

Le résultat est accumulé dans le struct `Results` (une ligne par
patient/côté/tâche — ANALYTIC1 à ANALYTIC4 sur des lignes séparées), avec
les colonnes PRE et POST côte à côte, plus le pic d'angle atteint
(`*_max_deg`, distinct du range) pour HT, GH et ST :
`PatientID, Side, Task, HT_PRE_deg, GH_PRE_deg, ST_PRE_deg, TX_PRE_deg,
HT_POST_deg, GH_POST_deg, ..., HT_PRE_max_deg, GH_PRE_max_deg, ST_PRE_max_deg,
HT_POST_max_deg, ..., Cycle_PRE, CycleAlert_PRE, ...` (plus de colonnes `_pct`
depuis octobre 2026 : sans objet en rotation, et recalculables depuis les
`_deg` en élévation). Valeurs lues sur le cycle retenu par `BestCycle.m`
(choisi sur HG en élévation, sur HT en rotation) ; en rotation (ANALYTIC3/4),
`HT_*_deg` est l'amplitude du signal signé et `HT_*_max_deg` la rotation
réalisée depuis la position de départ.

**Thorax (TX)** : le range est `max - min` de l'angle **signé** (voir
« Convention de signe des courbes »), car la flexion du thorax passe souvent
par zéro pendant le geste. Pas de pic pour le thorax (`max |angle|` mélangerait la
flexion au repos et l'extension au pic) : le thorax est décrit par son range
et par la flexion signée (`Modules.Posture`).

**Inclinaison latérale du thorax (TXlat)** : colonnes `TXlat_PRE_deg`,
`TXlat_POST_deg` (et `TXlat_ASYM_deg`), range sur l'angle signé du DOF1 X du
`Joint(11)` (+ = vers la droite ; angle du milieu de ZXY, petit, sans blocage
de cardan ni saut de ±180°), en plus de TX (flexion / extension). En abduction,
c'est surtout par l'inclinaison latérale que le tronc compense : r(HG moins HT,
ROM latéral) = 0.54 en POST contre 0.13 pour la flexion / extension. Hors
pourcentages.

Elle extrait aussi `HT_curve`/`GH_curve`/`ST_curve`/`TX_curve` (angle vs % cycle),
accumulées à part dans `Curves` (avec le `Task` d'origine) et tracées par la
fonction locale `PlotHTContributionsCurves` (aussi fusionnée dans
`ComputeClinicalContributionsFromDatabase.m`) — une figure séparée par
tâche (les tâches ne sont jamais moyennées ensemble, ce sont
des mouvements différents), PRE en rouge, POST en bleu, courbes
individuelles transparentes + moyenne en gras.

## Autre reporting : contributions fonctionnelles huméro-gravitationnelles (GH/ST/TX)

`Multi/Valeurs/Modules.Fonctionnel` — même patron que
`ComputeClinicalContributionsFromDatabase.m` ci-dessus, même décomposition
**Euler** (pas quaternion), même struct `Results`/`Curves`, même export
Excel, une figure PRE/POST par tâche. Seule différence : utilise **HG**
(huméro-gravitationnel, Joint 12/13 — orientation absolue de l'humérus
dans le référentiel patient-ICS/gravitationnel, séquence YXY, Wu et al.
2005) comme référence d'amplitude globale au lieu de **HT** (huméro-
thoracique, Joint 1/6).

Différence de mapping DOF : contrairement à HT, la séquence Euler de HG
n'est PAS conditionnée par la sous-tâche dans `Protocol01/Core/
ComputeKinematics.m` (seul `contains(..., 'ANALYTIC')` est testé, pas
ANALYTIC1 vs ANALYTIC2) — DOF1 X (position 1) = élévation pour ANALYTIC1/2,
DOF3 Y2 (position 3) = rotation axiale pour ANALYTIC3/4. GH/ST/TX : mêmes
joints et DOF que dans la version HT (y compris DOF2 Y pour ANALYTIC3/4).
**Attention ANALYTIC3/4** : bras le long du corps (élévation HG X ≈ 0), la
séquence YXY est proche du gimbal lock, Y1 et Y2 sont mal séparés —
vérifier `HG_*_deg` contre `HT_*_deg` avant de s'y fier.

Colonnes : `PatientID, Side, Task, HG_PRE_deg, GH_PRE_deg, ST_PRE_deg,
TX_PRE_deg, HG_POST_deg, ..., HG_PRE_max_deg, GH_PRE_max_deg, ST_PRE_max_deg,
HG_POST_max_deg, ..., Cycle_PRE, CycleAlert_PRE, ...` (plus de colonnes `_pct`)
(export Excel, feuille `Functional_Contributions` ; thorax : range signé, pas
de pic, comme ci-dessus).

## Convention de signe des courbes (`Multi/Valeurs/Orientation.m`, novembre 2026)

Remplace `abs()` et la correction des courbes ST et TX « inversées »
(`ApplyInversionCorrectionSTTX.m`, `InversionReference.m` et
`InversionReference_STTX.csv`, retirés le 26.11.2026). Utilisée par les
contributions cliniques et fonctionnelles, l'éligibilité controlatérale, la
qualité des courbes, le contrôle des courbes, les courbes moyennes et l'export
SHR.

**Problème.** `abs()` replie toute courbe qui passe par zéro : thorax en
flexion qui va de −10° à +5° (forme en W), ST qui part d'un repos positif, bras
qui démarre légèrement derrière zéro. Amplitudes sous-estimées, formes
inversées, et le sens biomécanique est perdu (toutes les courbes montent, ST
compris). La correction des courbes inversées compensait en partie, avec une
référence de cohorte et un repos remplacé par celui de la cohorte.

**Constat (207 épaules, 414 courbes par tâche, cycle retenu).** Le sens du
mouvement du DOF principal est fixé par l'articulation, la tâche et le côté :

| Articulation | Flexion | Abduction | Rot. externe | Rot. interne | Courbes dans ce sens |
|---|---|---|---|---|---|
| HG | − | − | − | + | élévations 99 %, aucune ne passe par zéro |
| HT | droite +, gauche − | − | − | + | 99 à 100 % |
| GH | + | − | − | + | 96 à 99 % |
| ST | − | − | − | + | 99 à 100 % |
| TX | + | + | variable | variable | élévations 95 à 98 % |

Les exceptions sont des sauts de cardan (n°118, 177, 45, 105, 30), des
élévations quasi nulles (n°12, 84, 34, 3, 171) ou un vrai mouvement inverse
du thorax (n°4, 5, 14, 170, 203).

**Méthode.**
* Courbe anatomique `x = Miroir(côté) × brut` : convention du côté droit pour
  les deux côtés ; seul HT en flexion (DOF3 Z) change de signe à gauche.
  Jamais repliée, signe biomécanique conservé : ST < 0 = rotation latérale,
  thorax > 0 = extension, HT et GH > 0 en flexion et < 0 en abduction, HG < 0 à
  l'élévation.
* Sens du mouvement `s = Orientation.sens(articulation, tâche)` (+1, −1 ; NaN
  pour le thorax en rotation axiale).
* Amplitude `*_deg` = max − min de `s × x` sur le cycle retenu
  (`BestCycle.range`) ; pic `*_max_deg` = valeur atteinte dans le sens du
  mouvement (`BestCycle.peak` de `s × x`) : grandeurs positives, comme avant.
* Une courbe dont l'excursion va contre `s` n'est plus « corrigée » : elle est
  gardée et signalée par les contrôles (alerte de `BestCycle.shape`, verdict
  `Inversee` de la qualité des courbes, « sens opposé » du contrôle des
  courbes).

Les colonnes `ST_*_corrected` et `TX_*_corrected` disparaissent des Excels et
du registre. Toute modification de la table recalcule les sections en cache
qui l'utilisent (dépendance `OrientationFile` dans MAIN).

En rotation (ANALYTIC3/4), le pic de HT, GH, ST et HG est la rotation réalisée
depuis la position de départ (`BestCycle.rotation`, déjà la règle de HT) : la
valeur ne dépend plus de l'angle de départ (ST en protraction, HG proche du
blocage de cardan bras le long du corps).

**Validation (26.11.2026, 207 épaules, run COHORTE, avant contre après).**
* Élévations : seules les valeurs des courbes qui passent par zéro changent
  (HT amplitude : 49 examens pré et 38 post, +3,7° en médiane, jusqu'à +18° ;
  GH et ST : une centaine chacun, +3 à +6° en médiane). HG : inchangé sauf
  n°172 (excursion inverse). Thorax : amplitude inchangée (déjà signée), courbe
  dépliée (moyenne de −9° à +5° au lieu d'un W plat autour de 11°).
* Pics : HT inchangé sauf 5 courbes de sens inverse ou à saut de cardan ; les
  11 pics ST décalés par la référence de la correction (n°45, 53, 72, 75, 81,
  93, 117, 124, 142) retrouvent leur valeur propre.
* Rotations : HT inchangé ; GH, ST et HG passent de l'angle absolu au pic à la
  rotation depuis le départ. HG en rotation externe garde 52 courbes sur 411
  avec un saut de ±180° (blocage de cardan) : valeurs à ne pas utiliser.
* Data_posture (E02_01, 189 épaules) : thorax, posture et cycles identiques ;
  ROM HT en flexion plus grand pour 43 examens pré et 31 post ; HG inchangé
  sauf n°172.
* SHR (TPC2_SHR, 182 épaules) : TestSHRFormulas (supprimé le 02.12.2026)
  donnait exactement les mêmes résultats (il orientait déjà lui-même les
  courbes signées).

## Épaules asymptomatiques (courbes vertes, clinical + functional)

`AsymptomaticSelection` (dans `userCommands_Multi.m`) liste les épaules
asymptomatiques retenues parmi les patients de `PatientSelection` :
`{ID patient, côté asymptomatique, 'PRE'/'POST', date de session}`. Le côté
est le côté **opposé** à celui de `PatientSelection` (l'épaule
controlatérale) ; la date est celle de la colonne PRE (col. 3) ou POST
(col. 4) de la ligne correspondante de `PatientSelection`, selon la condition
retenue. Le commentaire `% N` renvoie au numéro de ligne dans
`PatientSelection`.

Pas de retraitement des C3D : `runProtocol01` calcule toujours les deux
côtés et `PatientDatabase.mat` les garde, donc les courbes controlatérales
sont déjà dans la base. `MAIN_MULTI.m` passe la liste aux deux
fonctions via le quatrième argument :
`struct('AsymptomaticSelection', {AsymptomaticSelection})`. Si l'option est
absente ou vide, le comportement est inchangé.

**Correspondance** (fonction locale `findAsymptomaticSide`, dans les deux
fichiers) : même `PatientID`, même condition, côté différent du côté analysé
(`Database(i).Side` ; lève l'ambiguïté des patients présents sur deux lignes,
un côté chacune) et nom du dossier de session commençant par la date donnée.
La console affiche `Épaules asymptomatiques retrouvées : X / N` : si X < N,
certaines épaules n'ont pas été retrouvées dans la base.

**Tracé.** Sur les figures `PlotHTContributionsCurves` /
`PlotHGContributionsCurves`, les courbes de chaque épaule asymptomatique sont
en vert transparent et leur moyenne en vert gras (`n` en légende), à côté des
courbes PRE (rouge) et POST (bleu) des patients, par tâche. Les courbes des
patients (côté de `PatientSelection`, PRE/POST) ne changent pas.

**Signes.** Même convention que les patients (`Orientation.m`), côté de
l'épaule asymptomatique.

**Export.** Feuille séparée dans chaque Excel (`Clinical_Asymptomatic`,
`Functional_Asymptomatic`), une ligne par épaule/tâche pour la seule condition
retenue : `Numero, PatientID, Side, Task, Condition, HT_ASYM_deg` (ou
`HG_ASYM_deg`), `GH/ST/TX_ASYM_deg`, `*_ASYM_max_deg` (sauf
thorax). Les feuilles
principales (`Clinical_Contributions`, `Functional_Contributions`) sont
inchangées.

**Contrôle qualité.** Même option passée à
`Modules.QualiteCoR` (5e argument) et
`Modules.QualiteCourbes` (`Opts`) :

* `CoR_Asymptomatic` (dans `CoRQuality_Summary.xlsx`) : une ligne par épaule,
  condition retenue seulement — résidu SCoRE du côté asymptomatique
  (`Session.SCoRE.R/.L`), RMS des clusters, `Flag` au même seuil. Pas sur la
  figure.
* `Curve_Quality_Asymptomatic` + `Summary_Asymptomatic` (dans
  `CurveQuality_Summary.xlsx`) : mêmes colonnes et mêmes critères
  (`Rough`, `Inversee`) que `Curve_Quality`, mais scorées **à part** (référence
  = moyenne des asymptomatiques seules, comme la correction ST/TX ci-dessus) :
  les verdicts des patients ne changent pas. Pas sur les figures. Avec ~26
  épaules par groupe, les z-scores robustes sont moins stables que sur la
  cohorte patients.

## Autre reporting : posture (inclinaison thoracique + Moroder)

`Multi/Valeurs/Modules.Posture` recharge `PatientDatabase.mat` et lit
`Trial(k).Joint(11).PostureSummary`, déjà calculé pendant le run C3D par
`Protocol01/Core/Thorax/ComputeThoraxPosture.m` (rien n'est recalculé) :

* `Inclination_<C>_deg` : `thoracic_curvature_angle`, angle 3D TV8→CV7 vs
  verticale, moyenne des 100 premières frames (0° = thorax vertical)
* `SIR_<C>_deg` : `SIR_R`/`SIR_L` du côté de la ligne, |ST DOF2 Y| (Joint 3/8),
  moyenne des 100 premières frames — approximation cinématique de la SIR de
  Moroder (mesurée sur CT), **non validée**
* `Moroder_<C>` : `A` (≤ 36°) / `B` (≤ 46°) / `C` (> 46°)
* `Protraction_<C>_deg`, `MedialRotation_<C>_deg`, `AnteriorTilt_<C>_deg`
  (décembre 2026) : orientation scapulothoracique au repos, `Protraction_R/L`,
  `MedialRotation_R/L`, `AnteriorTilt_R/L` du côté de la ligne, moyennes des
  100 premières frames des angles YXZ de la scapula / thorax (Joint 3/8,
  conventions de côté de `ComputeKinematics`) : protraction = DOF Y signé (la
  SIR en est la valeur absolue), rotation médiale = DOF X, bascule antérieure =
  − DOF Z ; positif = protraction, rotation médiale, bascule antérieure. NaN
  pour `CALIBRATION3` (angles d'Euler non calculés) et pour les épaules
  traitées avant l'ajout (relancer l'étape 1). Exportées vers le registre
  (variables `Protraction_deg`, `MedialRotation_deg`, `AnteriorTilt_deg`)

(`<C>` = `PRE`/`POST`.) Une ligne par patient/côté analysé/tâche, pour
`CALIBRATION3` (`STATIC3` sur les sessions plus anciennes, reporté sous
`CALIBRATION3`), `ANALYTIC1` et `ANALYTIC2`. L'inclinaison est propre au thorax,
donc identique pour les deux côtés d'un patient `RL`.

`Modules.Posture(DatabaseFile, PostureOutputFile, ResultsFolder, Opts)` :
Excel `Posture_Summary.xlsx`, feuille `Posture`.

**Figures** (`PlotPostureDistribution`, fonction locale) : une par tâche, 3x2,
PRE (rouge) vs POST (bleu) vs asymptomatique (vert) :

* inclinaison thoracique : points individuels + médiane/IQR, seuils des types
  d'inclinaison ; une valeur par patient (dédoublonnée pour les `RL`)
* SIR : idem, seuils 36° (A/B) et 46° (B/C) ; une valeur par côté
* % de types d'inclinaison I-A / I-B / I-C par groupe (construits comme
  Moroder : moyenne ± 1 SD de l'inclinaison PRE de la tâche)
* % Moroder A / B / C par groupe
* inclinaison par strates de 5° (5-10 … 45-50), % de chaque groupe par
  strate (barres groupées), lignes aux seuils des types ; valeurs < 5° ou > 50°
  non tracées, comptées dans le titre

**SIR > 100° = outlier** (valeurs aberrantes, à traiter plus tard) : exclu des
distributions et des pourcentages Moroder, nombre d'exclus par groupe indiqué
dans le titre. L'Excel, lui, garde toutes les valeurs telles quelles.

**Flexion thoracique signée** (`summariseThoraxFlexion`, fonction locale de
`Modules.Posture`, 3e sortie `ThxFlex`) : lecture seule des cycles
déjà stockés (thorax `Joint(11).Euler` DOF3 Z, négatif = flexion, positif =
extension ; pic d'élévation repéré sur HG `Joint(12/13)` DOF1), ANALYTIC1/2,
PRE et POST. Sur le cycle retenu par `BestCycle.select` (le même que les
valeurs HG/HT ; moyenne des cycles si aucun cycle retenu) : `Start` (3 premières frames), `AtPeak`
(frame du pic HG), `Change` = AtPeak moins Start (> 0 = le tronc se redresse
pendant l'élévation), `Min`/`Max`. Feuille `Thorax_Flexion_Signed` de
`Posture_Summary.xlsx`, une ligne par patient/côté, colonnes au format de
`Data_posture.xlsx` (ex. `analytic1_TXflex_Change_Post`). Même calcul pour les
épaules asymptomatiques (cycles du bras sain, session retenue) : feuille
`Thorax_Flexion_Signed_Asym`, colonnes `<tâche>_TXflex_<stat>_Asym` + `Condition`.
Même résumé pour l'inclinaison latérale du thorax (DOF1 X), après les colonnes
de flexion : `<tâche>_TXlat_<Start|AtPeak|Change|Min|Max>_<Pre|Post|Asym>`,
signe ramené au bras mesuré (> 0 = le tronc penche du côté opposé au bras).
Élévations bilatérales : en POST, le tronc penche du côté opposé au bras opéré
(vers le côté sain) ; pour le bras sain, la valeur est donc en général négative.
Ces colonnes, et `<tâche>_ROM_ThoraciqueLateral_<Pre|Post|Asym>`, sont aussi
dans `Data_posture.xlsx` (feuilles `Cinematique`, `Cinematique_thorax` et leurs
versions `_Asym`).

**Génération de `Data_posture.xlsx`** (depuis le 27.11.2026) : fichier de
sortie libre du projet E02_01 dans le registre (`Registre_Epaule`, carte
« Fichiers de sortie », écrit dans le dossier de l'article) : une feuille
`Analyse`, une ligne par épaule retenue (Numéro, ID dossier, Côté, Dans la
cohorte) et une colonne par variable choisie (`HT_deg_ANALYTIC1_PRE`,
`TXflex_Change_ANALYTIC2_POST`, `Inclination_deg_ASYM_ANALYTIC2_PRE`...),
plus les épaules opérées hors cohorte dont l'épaule saine sert de référence
(n°164). Seules les variables lues par les analyses sont choisies (posture
pré, amplitudes HG HT GH ST thorax et inclinaison latérale, pics HG HT GH ST,
départ et variation de la flexion du thorax, variation latérale, et les mêmes
pour l'épaule saine) ; AtPeak, Min, Max, nCycles du thorax, `Controle_cycles`
et `Dans_cohorte_175` ne sont plus exportés. Les analyses lisent les feuilles
de l'ancien format par `Outils/ReadPostureSheet.m`, qui les reconstruit à partir
de la feuille `Analyse` (ancien fichier lu tel quel ; SIR absente du registre
depuis le 09.12.2026, regroupée sous la protraction : `Rotation_scapulaire_interne_*`
= valeur absolue de `Protraction_deg`) : sorties identiques à
l'arrondi du registre près (6 chiffres significatifs, écart relatif < 1e-3,
vérifié le 27.11.2026 sur Correlation_Posture_ROM, Inclination_Classification,
Asymptomatic_Comparison et SHR_Formulas). `SHR_Curves.xlsx` (projet TPC2_SHR)
de même : une feuille par courbe (`ANALYTIC2_HT_Clinique_oriente`,
`ANALYTIC2_GH_Clinique`...), lue par `readCondition` de `SHRReportingPost.m`.

**Épaules asymptomatiques vs rTSA** (`Multi/Analyses/F3_Patient/E02_01_Posture/AsymptomaticComparison.m`,
section de `Analyses/F3_Patient/E02_01_Posture/MAIN_E02_01.m`, sortie `AsymptomaticOutputFile`) : lit les feuilles
`Posture_Asym`, `Cinematique_Asym`, `Cinematique_pics_Asym` et
`Cinematique_thorax_Asym` de `Data_posture.xlsx` (26 épaules controlatérales
saines, une session PRE ou POST chacune, suffixe `_Asym`), en plus des
feuilles patients. 1) Valeurs de référence (HG, HT, HG moins HT, thorax,
saines vs rTSA PRE et POST, Welch et g de Hedges). 2) Même patient, même
session : côté opéré moins côté sain (t apparié, % du côté sain). 3) Posture
de la session x HG / HT du côté sain (Pearson, IC 95 % de Fisher) vs rTSA
POST, et posture x déficit opéré moins sain. Les élévations ANALYTIC1/2 sont
**bilatérales** : le thorax est commun aux deux côtés, donc pas de référence
« saine » pour la compensation par le tronc (thorax apparié = contrôle,
écart attendu nul). 26 épaules : exploratoire.

**Courbes moyennes des trois populations**
(`Multi/Analyses/F3_Patient/E02_01_Posture/PlotMeanCurvesFromDatabase.m`, section de `MAIN_E02_01.m`) : lit les
cycles stockés dans la base pour les patients de la feuille `Posture` (rTSA
PRE et POST, côté opéré) et les épaules de `Posture_Asym` (côté sain, session
retenue). HG, HT, GH (DOF de la tâche, valeur absolue), ST rotation latérale
(signée, sens harmonisé entre côtés) et thorax (flexion signée), moyenne ± 1 SD
par population, flexion et abduction (figure 2 x 5). Sortie `Curves` :
`Curves.<PRE|POST|ASYM>.<ANALYTIC1|ANALYTIC2>.<HG|HT|GH|ST|TX>` = [n x 101].
Deux figures de vue d'ensemble (flexion, abduction ; 3 x 5) montrent en plus la
courbe de chaque épaule (gris) sous la moyenne de chaque population, pour
repérer les courbes atypiques. `PlotMeanCurvesFromDatabase(Curves)` retrace
toutes les figures sans relire la base ; un 3e argument limite les mesures
tracées, ex. `PlotMeanCurvesFromDatabase(Curves, '', {'HG', 'HT', 'TX'})`.

**Contrôle des courbes patient par patient**
(`Multi/Analyses/Controles/CheckCurvesFromDatabase.m`, section 2 de `MAIN_MULTI.m`) : mêmes
populations, joints, DOF et conventions que `PlotMeanCurvesFromDatabase`, mais
tous les cycles, les 3 DOF et le signal signé sont gardés. Contrôles par
épaule x session x tâche x mesure : saut > 90° entre deux échantillons (angle
qui franchit ±180°), excursion de sens opposé au mouvement attendu, forme inversée ou
atypique (r avec la moyenne du groupe), ROM extrême (z robuste), cycles
dispersés, écart entre l'angle d'Euler et l'élévation 3D de HT et GH
(acos(cos DOF1 cos DOF3), indépendante de la séquence, avec l'angle du milieu
au pic pour repérer le blocage de cardan), verdict de
`Modules.QualiteCourbes` si fourni. Sorties dans `CurveCheckFolder`
(OneDrive) : `QC_courbes.xlsx` (feuilles `QC_courbes`, `Synthese`, `Sauts` avec
les valeurs de `Data_posture`), figures de contrôle par tâche et GH Euler vs
3D. Renvoie aussi `Cycles` pour relancer sans relire la
base : `CheckCurvesFromDatabase(CurveCycles, PostureDataFile, CurveCheckFolder)`. Limites connues : GH en flexion
(séquence ZXY) approche le blocage de cardan (élévation et rotation axiale
mélangées, valeurs d'Euler peu fiables au dessus d'environ 90° d'élévation) ;
quelques courbes HT franchissent ±180° et sont repliées par la valeur absolue.

**Illustrations des mesures** (`Multi/Analyses/F3_Patient/E02_01_Posture/PlotMeasureIllustrations.m`, section
de `MAIN_E02_01.m`) : sur un patient réel (Numero donné, ou patient
représentatif choisi automatiquement : type B, valeurs proches de la moyenne,
session PRE non corrigée pour le SXS), retraite ses sessions PRE et POST par
`runProtocol01` (copie locale montée sur un lecteur virtuel `subst`, BTK
échouant sur les chemins accentués ou trop longs) et produit, avec une
silhouette schématique du patient : 1) l'inclinaison thoracique assis et
debout (vue sagittale, même échelle) ; 2) la SIR (vue de dessus dans le repère
du thorax, 1re rotation Y de YXZ, côté gauche avec la convention de
`ComputeKinematics`) ; 3) HG et HT au repos et au pic, en flexion (vue
sagittale) et en abduction (vue de face), avec les courbes de l'essai. Valeurs
affichées = valeurs du pipeline. Export PNG, PDF vectoriel et SVG (formes et
textes séparés, modifiables dans Inkscape) dans `IllustrationFolder`
(`Figures/Sources/Illustrations` du dossier de soumission de l'article, un seul
dossier depuis le 10.12.2026), avec les fichiers retouchés dans Inkscape
(`*_inkscape.svg`, à ne pas écraser). Ces sorties servent de support : les
Figures 1 (repères et angles d'élévation) et 2 (mesures de posture) de
l'article sont des schémas dessinés hors du dépôt (SVG à textes éditables
dans `Figures/Sources`, scripts Python dans `Figures/Sources/Scripts`, PNG
1000 dpi rendu par Inkscape).

**Stratification de l'inclinaison et seuil critique**
(`Multi/Analyses/F3_Patient/E02_01_Posture/InclinationClassification.m`, section de `MAIN_E02_01.m`, sortie
`InclinationOutputFile`) : lit le même `Data_posture.xlsx`. 1) Types I-A / I-B /
I-C construits comme Moroder (moyenne ± 1 SD), vérifiés par k-means 1D exact
(variance expliquée k = 2 à 5) et mélange de gaussiennes (BIC k = 1 à 4) ;
kappa vs Moroder A/B/C ; élévation POST par type (Kruskal-Wallis, epsilon²,
écart type 3 moins type 1). 2) Mauvais résultat = pic HG POST < 90° : ROC (AUC,
seuil de Youden, IC bootstrap), régression segmentée, % par tranche de 5°.
Debout et assis, SIR en comparaison ; sans Statistics Toolbox.

**Corrélation inclinaison vs SIR** (`CorrelatePosture`, fonction locale) : par
tâche et par groupe (PRE, POST, asymptomatique), paires (inclinaison, SIR) de
la même session et du même côté, **uniquement dans la plage plausible :
inclinaison ∈ [0, 50]° et SIR ∈ [10, 60]°** (hors plage exclus, comptés
par groupe dans le titre et rappelés en bas de la figure ; axes fixés sur
cette plage ; colonne `nExcluded_OutOfRange` dans l'Excel). Plage propre à
cette analyse : les graphes de distribution gardent le seuil SIR > 100°.
Pearson r (linéaire) et
Spearman ρ (monotone, rangs avec ex-aequo au rang moyen), p bilatéral par la
loi de Student (df = n-2, calculé sans Statistics Toolbox), pente/ordonnée de
la régression SIR ~ inclinaison. Feuille `Correlation_Incl_SIR` (une ligne
par tâche/groupe) + une figure par tâche (nuages 1x3, droite de régression,
lignes aux seuils 36°/46°). Un patient `RL` donne deux paires
partageant la même inclinaison (non indépendantes) ; pas de correction pour
comparaisons multiples (3 tâches x 3 groupes).

**Analyses de l'article posture** (octobre 2026 : l'ancienne `CorrelatePostureROM.m`, trop longue, est découpée en trois fonctions et un fichier d'outils ; résultats identiques, vérifiés feuille par feuille). Les trois fonctions lisent `PostureDataFile` (`Data_posture.xlsx` du dossier OneDrive `05_Ressources/01_Data/01_Etudes/E02_01_Posture_rTSA`, généré par le registre pour les épaules du projet E02_01 ; appariement par `Numero`, aucune exclusion, rien n'est recalculé) et écrivent chacune leurs feuilles dans `CorrelationROMOutputFile` (`Multi/Results/Correlation_Posture_ROM.xlsx`). Postures, métriques et tâches sont définies une seule fois dans `PostureUtils.defs()`.

- `Multi/Analyses/F3_Patient/E02_01_Posture/CorrelatePostureROM.m` (**H2**) : corrélations posture PRE (inclinaison assis `Inclinaison_thoracique_Pre`, debout `Inclinaison_thoracique_Pre_Calibration3`, SIR) x élévation HT et HG, PRE et POST, flexion (ANALYTIC1) et abduction (ANALYTIC2), ROM (feuille `Cinematique`) et pic (feuille `Cinematique_pics`) : 48 tests, Pearson, Spearman, pente en °/°. Feuille `Correlation_ROM`. Pas de figure.
- `Multi/Analyses/F3_Patient/E02_01_Posture/AnalyseThoraxContribution.m` (**H1**) : mouvement du thorax pendant le geste (feuille `Cinematique_thorax`) : position au repos (contrôle vs inclinaison), extension au pic d'élévation HG (moyenne, IC 95 %, % qui se redressent, POST moins PRE apparié), inclinaison latérale au pic (> 0 = côté opposé au bras, % qui penchent du côté opposé), extension vs inclinaison PRE ; amplitude du thorax (ROM du signal signé, flexion / extension et inclinaison latérale) ; vérification : HG moins HT vs mouvement du thorax (pente attendue proche de 1) et dispersion de HG moins HT (la moyenne n'est pas interprétée : HT Cardan et HG YXY n'ont pas la même définition). Feuilles `Thorax_Contribution` et `Thorax_Flexion`. Pas de figure.
- `Multi/Analyses/F3_Patient/E02_01_Posture/PostureSecondaryAnalyses.m` (secondaire) : types de Moroder en % vs Moroder et al. 2024 (681 rTSA, 33 / 48 / 19 %, chi² 2 x 3) et inclinaison x SIR (feuilles `Moroder_Distribution`, `Correlation_Incl_SIR`) ; inclinaison assis vs debout (Bland-Altman, ICC(A,1), t apparié, % de changement de type ; répétabilité assise flexion vs abduction PRE et stabilité PRE → POST debout et assis, r et ICC(A,1) ; feuille `Seated_vs_Standing`) et association avec l'amplitude HG par tâche et groupe (r debout et assis, test de Meng, modèle commun HG ~ debout + assis ; feuille `Seated_vs_Standing_HG`, cinquième sortie `SitStandHG`, 09.12.2026 ; colonnes `Inclinaison_thoracique_Pre_Analytic1`, `_Post`, `_Post_Calibration3` lues par `ReadPostureSheet`) ; HG moins HT vs posture (pente, IC 95 %, p vs 0 et vs -1, thorax vs posture, Meng, Rosenthal et Rubin 1992 ; feuille `HG_minus_HT`). Une figure par analyse (axe SIR borné à 70°, affichage seulement).
- `Multi/Analyses/F3_Patient/E02_01_Posture/PostureUtils.m` : outils communs en méthodes statiques (`defs`, `readSheet`, `getCol`, `getText`, `alignCol`, `pearsonP`, `spearmanP`, `meanCI`, `slopeTest`, `fmtP`...), sans Statistics Toolbox.

- `Multi/Analyses/F3_Patient/E02_01_Posture/PlotArticleFigures.m` : Figures 3 à 6 de l'article (numérotation du manuscrit depuis le 10.12.2026 ; les Figures 1 et 2 sont les schémas décrits plus haut), textes en anglais sans tiret, signes moins typographiques, Arial 8 pt, PRE rouge et POST bleu. Dans `ArticleFigureFolder` (`04_Outputs/01_Publications/01_Etude/2026_Impact of thoracic posture rTSA/01_Submission/Figures`, à côté du manuscrit) : `Figure N.png` à la racine, 1000 dpi RGB, rendu par Inkscape depuis le SVG (`exportgraphics` et `print` effacent des morceaux de texte au-delà d'environ 4096 px de large ; repli MATLAB à 600 dpi avec un avertissement si Inkscape manque), `Figure N.pdf` et `Figure N.svg` dans `Sources`, figures hors article dans `Sources/Other` (PDF, PNG 600 dpi, SVG). Toutes les comparaisons portent sur l'amplitude (max moins min, colonnes `_ROM_` de la feuille `Cinematique` ; le terme ROM n'apparaît plus dans les figures). `Figure 3` comparaison appariée PRE / POST (depuis le 15.12.2026, demande des tuteurs ; 17 cm de large) : boîtes PRE et POST (médiane, Q1 à Q3, moustaches à 1.5 écart interquartile) reliées épaule par épaule par des lignes grises, A amplitude HG, B amplitude du thorax (flexion / extension et inclinaison latérale), C part du thorax dans l'amplitude HG (amplitude du thorax / amplitude HG x 100, indicatif, axe borné à 100 % avec le nombre de rapports au-delà), flexion et abduction ; au-dessus de chaque paire, différence médiane POST - PRE [IC 95 % bootstrap, 2000 tirages] et p du test des rangs signés de Wilcoxon (`PostureUtils.wilcoxonSigned`, approximation normale corrigée des ex aequo, identique à `signrank` en mode approché) ; deuxième sortie `Share` (médiane et IC 95 % de la part par groupe, texte 3.1) et sixième sortie `Paired` (variable, tâche, composante, n, médianes PRE et POST, différence médiane avec IC 95 %, p de Wilcoxon, plus le SHR des épaules analysées avant et après, non tracé), affichées dans la console, pas d'Excel ; `Figure 4` contribution du thorax à épaule égale (régression HG ~ HT + thorax flexion / extension + thorax inclinaison latérale, figure de régression partielle de la composante principale, A flexion et B abduction, pente [IC 95 %] en légende, sans p, tableau `Decomp` dans la console : R² épaule seule et complet, coefficients) ; `Figure 5` (ex-`Fig7_Posture_matrix`, 09.12.2026, remplace les nuages SIR x HG) : matrices posture PRE x amplitude HG des modèles M0 à M3 de `AdjustedPostureModels` en 2 x 2, au format de la Fig. 4 de Moissenet et al. (depuis le 15.12.2026 ; M0 non ajusté, M1 + âge, genre, IMC, M2 + douleur PRE de la tâche, M3 + amplitude HG PRE de la même tâche, POST seulement et NA en PRE ; ordre revu le 15.12.2026 pour que les modèles soient emboîtés en PRE aussi), lignes = inclinaison thoracique debout (libellée « Standing inclination », groupe « Thoracic ») et orientation scapulothoracique au repos au début de l'essai assis ANALYTIC2 (protraction, rotation médiale, bascule antérieure ; colonnes `Protraction_scapulaire_Pre`, `Rotation_mediale_scapulaire_Pre`, `Bascule_anterieure_scapulaire_Pre` lues par `ReadPostureSheet` dans Data_posture du registre), colonnes = flexion et abduction PRE et POST ; case = pente B (°/°, couleur, échelle symétrique commune aux 4 matrices) et r de Pearson (M0) ou partiel, étoiles = p de Holm sur les associations de chaque modèle (16, 8 pour M3 ; `PostureUtils.holm`), 17 cm de large, cases dessinées en patchs vectoriels (l'import PDF d'Inkscape abîme `imagesc`) ; quatrième sortie `Matrix` = table de `AdjustedPostureModels` (modèle, B, IC 95 %, r, p, p de Holm, p de Holm HC3) affichée dans la console. Figure sautée avec un avertissement tant que Data_posture n'a pas ces colonnes. `Figure 6` (ex-`Fig8_Posture_SHR_matrix`, 09.12.2026, H3 depuis le 10.12.2026) : matrices des modèles M0 à M3 de H3 de `AdjustedPostureModels`, mêmes covariables que la Figure 5 (depuis le 15.12.2026 ; M3 = amplitude HG PRE de la même tâche, POST seulement, le SHR PRE n'existant que chez 48 et 43 des épaules POST ; mêmes épaules dans tous les modèles), mêmes lignes et colonnes, résultat = SHR de Robert-Lachaine en montée (source SHR du registre, `SHR_montee_30_90`, colonnes `<tâche>_SHR_montee_<Pre|Post>` de la feuille `Cinematique`), épaules dont la courbe va jusqu'à 90° de HT dans la tâche et l'examen (`HT_fin_montee_30_90` ≥ 87°, à une image du cycle près, colonnes `<tâche>_SHR_fin_<Pre|Post>` ; SHR = 0 exclu : HT à moins de 30° depuis le repos, plage vide et courbe de zéros de `ComputeSHR`, donc sous les 90° de toute façon) ; régression de ln(SHR) sur la posture, case = variation du SHR en % par degré, 100 (exp(B) - 1), et r de Pearson (M0) ou partiel ; Holm sur les associations de chaque modèle (16, 8 pour M3), séparé de la Figure 5 ; échelle commune aux 4 matrices ; n sous chaque colonne ; cinquième sortie `MatrixSHR` = table de `AdjustedPostureModels` (modèle, variation du SHR en % par degré avec IC 95 %, r, p, p de Holm, p de Holm HC3 ; Table S4). `AdjustedPostureModels` porte le seuil `SHRFinMin` (`CheckRegressionAssumptions` reprend la même valeur). Dans `Sources/Other` : amplitude du thorax (`ThoracicAmplitude_<tâche>`), amplitude du thorax x amplitude HG (`ThoracicAmplitude_vs_HG_<tâche>`) et inclinaison debout PRE x amplitude HG (`Inclination_vs_HG_<PRE|POST>_<tâche>`). Renvoie une table des n, moyennes, r, p et pentes affichés (colonne du nom de fichier).

**SHR (scoping review, novembre 2026).** Depuis le 26.11.2026, `SHR_Curves.xlsx` est écrit par le registre (`Registre_Epaule/shr_curves.py`, projet `TPC2_SHR` : critères du projet E02_01 et aucun saut de cardan GH ni ST, bouton « Générer » SHR_Curves.xlsx) dans `SHRDataFolder` (`05_Ressources/01_Data/01_Etudes/TPC2_SHR_calculation_rTSA`), sans relire les .mat ; même fichier que la fonction ci-dessous (vérifié sur 189 épaules, écart au plus 0,00005°, arrondi du registre). `Analyses/F5_SHR/TPC2_SHR/MAIN_TPC2.m` ne lance que `SHRReportingPost(SHRDataFolder, ...)`. `Multi/Analyses/F5_SHR/TPC2_SHR/ExportSHRCurvesFromDatabase.m` (contrôle) : courbes HT, GH et ST point par point (101 points, 0 à 100 % du cycle), PRE et POST, flexion (ANALYTIC1) et abduction (ANALYTIC2), pour les patients et le côté retenu de `PostureDataFile` (mêmes lignes que la feuille `Cinematique`). Aucun recalcul : ce sont les courbes de `ComputeClinicalContributionsFromDatabase` (cycle retenu `BestCycle`, angle signé, voir « Convention de signe des courbes »), obtenues avec `Opts.Export = false` et `Opts.Plot = false` (troisième sortie `Curves`). Excel `SHRCurvesOutputFile` (`SHR_Curves.xlsx`) : une feuille par tâche et articulation (`analytic1_Humerothoracique`...) et une feuille `Cycle_retenu` (cycle, alerte). Renvoie `SHR.ANALYTIC1/2` (matrices patients x 101), l'entrée des formules de SHR.
`Multi/Analyses/F5_SHR/TPC2_SHR/SHRReportingPost.m` (décembre 2026, abstract ISB 2027) lit les feuilles orientées `ANALYTIC2_HT/GH/ST_Clinique_oriente` de `SHR_Curves.xlsx` (abduction, session POST, patients déjà triés par le registre) et compare les familles de la scoping review selon trois formats de reporting. Montée du bras : repos = 3 premiers points, pic = 10 points autour du maximum de HT, mêmes points pour HT, GH et ST ; session exclue si HT monte de moins de 15° (`Opts.MinElevation`), ratio vide si |dénominateur| < 1° ; à un angle, GH et ST sont lus quand HT franchit l'angle sur la montée (`SHRFormulas.atAngle`, vide si HT part au-dessus ou ne l'atteint pas). Familles : A GH:ST = ΔGH / ΔST, B TH:ST = ΔHT / ΔST, C TH:GH = HT / GH à la fin du segment, D contributions ST et GH = 100 × ΔST / ΔHT et 100 × ΔGH / ΔHT (%). Formats : overall mean ratio (repos → pic), discrete ratio (tranches de 30° de HT, `Opts.Brackets` ; C à la borne haute), continuous contribution (cumulée du repos à chaque degré de HT, `Opts.ContGrid` ; à 150°, elle contient encore les tranches précédentes, contrairement au discrete qui ne prend que la variation dans la tranche). Tests entre formats à 60, 90, 120 et 150° (fonctions locales, sans Statistics Toolbox) : ANOVA à mesures répétées (Greenhouse-Geisser) et Friedman, Holm sur les 20 tests omnibus, post-hoc t appariés et Wilcoxon (Holm sur les 3 paires) ; C : t apparié et Wilcoxon (discrete = continuous) ; normalité des résidus et des différences (Shapiro-Wilk, algorithme de Royston) : ratios non normaux, tests non paramétriques retenus pour l'abstract. Sorties : `SHR_Reporting_POST.xlsx` dans `Opts.OutputFolder` (`SHRTableFolder` depuis MAIN_TPC2 ; feuilles `Tableau_abstract`, `Resume`, `Overall_Discrete`, `Tests_ANOVA`, `Tests_posthoc`, `Tests_normalite`, `Continuous_<famille>`) et figures `SHR_Reporting_POST` (grille familles × formats, points individuels) et `SHR_Reporting_POST_abstract` (une colonne ISB de 86 mm) dans `Opts.FigureFolder`, en médiane [Q1–Q3] (`Opts.Center`, `'mean'` : moyenne [IC 95 %]). Rien n'est écrit dans `SHRDataFolder`. La comparaison PRE / POST préliminaire (`TestSHRFormulas.m` : plages d'élévation, intervalles d'analyse, PRE vs POST, Spearman) a été supprimée le 02.12.2026.

Épaules asymptomatiques : avec `Opts.AsymptomaticSelection` (passé par
`MAIN_MULTI.m`, voir section « Épaules asymptomatiques »), une
feuille séparée `Posture_Asymptomatic`, une ligne par épaule/tâche pour la
seule condition retenue : `Numero, PatientID, Side, Task, Condition,
Inclination_deg, SIR_deg, Moroder` (SIR/Moroder du côté
asymptomatique). Même correspondance que pour les courbes vertes ; la console
affiche `Épaules asymptomatiques retrouvées : X / N`. La feuille `Posture`
est inchangée. Les trajectoires
marqueurs n'étant pas gardées dans la base (`FilterTrialForDatabase.m`), toute
autre définition de l'inclinaison (fenêtre, projection, marqueurs) demande de
relancer `MAIN_MULTI.m`.

## Autre reporting : qualité de la reconstruction du CoR (SCoRE)

`Multi/Valeurs/Modules.QualiteCoR` recharge `PatientDatabase.mat` et
lit, pour chaque patient/côté analysé, la qualité de la calibration du centre
de rotation glénohuméral (SCoRE, Ehrig et al. 2006) déjà calculée pendant le run
C3D (`Core/CoR/ComputeSCoRE.m`) :

* `Database(i).PRE/POST.Session.SCoRE.R/.L.residual_mm` : `[1xN]`, agrément du
  CoR estimé via la scapula (Ti) et via l'humérus (Tj), par frame de calibration
* `Database(i).PRE/POST.Session.SCoRE.R/.L.clusterRMS.scapula_mm/.humerus_mm` :
  scalaire, RMS du fit rigide des clusters

**Une seule valeur par patient/côté/condition, pas par tâche** : la calibration
SCoRE est faite une fois par session en poolant des essais fixes (`ANALYTIC2`,
`ANALYTIC4`, `FUNCTIONAL1`, `FUNCTIONAL3` par défaut), puis réutilisée pour
reconstruire tous les essais de la session (ANALYTIC1 inclus).

`Modules.QualiteCoR(DatabaseFile, CoRQualityOutputFile, ResultsFolder, ThresholdMM)` :
Excel `CoRQuality_Summary.xlsx`, feuille `CoR_Quality`, une ligne par
patient/côté, PRE et POST côte à côte :
`SCoRE_Residual_PRE_mean_mm/_max_mm/_nFrames`, `ClusterRMS_Scapula_PRE_mm`,
`ClusterRMS_Humerus_PRE_mm`, `Flag_PRE` (idem POST). `Flag` = `OK` /
`A verifier` selon `ThresholdMM` (30 mm par défaut, appelé avec 30 depuis
`MAIN_MULTI.m`) appliqué au résidu moyen. **Ce seuil n'est pas
validé** (aucune référence dans le code : les distances à un CT gold standard
de `ComputeCTGoldStandardCoR.m`, ~20-28 mm, ne sont pas la même métrique) ; à
ajuster d'après le graphe. Figure : bar chart trié par pire résidu, PRE en
rouge/POST en bleu, ligne au seuil.

## Autre reporting : validité des courbes HT/HG/GH/ST/TX

`Multi/Valeurs/Modules.QualiteCourbes` détecte les courbes angulaires
cycle-normalisées anormales pour HT, HG, GH, ST et TX (ANALYTIC1/2, PRE/POST),
avec les MÊMES courbes que les sorties clinical/functional (`abs()` par cycle
puis moyenne des cycles) et les mêmes joints/DOF. Callable à tout moment :
`Modules.QualiteCourbes(DatabaseFile, CurveQualityOutputFile, ResultsFolder, Opts)`.

**Référence.** Par groupe (tâche + métrique, PRE/POST/côtés confondus), la
courbe moyenne, recalculée sans les courbes flaguées (2 passes).

**Critères d'exclusion** (colonne `Reason`, verdict `Forme aberrante`, sinon
`OK`) :

* `Rough` : forte discontinuité, z-score robuste (médiane/MAD) du log du maximum
  de la dérivée seconde > `ZThresh` (3) : sauts, pics
* `Inversee` : corrélation de Pearson signée avec la référence
  (`Corr_vsMean`) < `CorrThresh` (0) : courbe à l'opposé de la moyenne

Colonnes informatives (n'entrent pas dans le verdict) : `MaxResid_deg`,
`RMSE_fit_deg`, `Fit_scale`, `Fit_offset_deg` (ajustement `c ~ a*t + b`,
`a >= 0`) et, sur le brut signé, `Range_raw_deg`, `CrossesZero`, `Raw_ExcSign`.
TX (joint unique partagé) : une seule ligne par patient, seule l'inversion est
testée (pas la rugosité). Les seuils sont provisoires (aucune référence
validée).

**Sorties.** Excel `CurveQuality_Summary.xlsx` (feuilles `Curve_Quality`, une
ligne par courbe, et `Summary`, comptages par tâche/métrique). Figures, par
tâche : courbes `abs` avec les outliers en rouge, courbes brutes signées, et
courbes avec la « correction inversée » (ST et TX : courbes inversées
corrigées en vert, moyenne tiretée recalculée avec elles). Une figure
interactive ANALYTIC2 (un patient à la fois, `a` = suivant, `q` = précédent,
cliquer d'abord sur la figure) et sa figure « Diagnostic patient » (brut, `abs`
et 4 corrections candidates avec `r` et ROM, et sens de l'excursion brute par
rapport à la cohorte). Ces corrections ne modifient que les figures (diagnostic historique). Depuis
le 26.11.2026 les courbes scorées sont orientées dans le sens du mouvement
(`Orientation.oriente`, sans abs) : `Inversee` ne relève plus qu'un vrai
mouvement de sens opposé.

## Autre reporting : éligibilité de l'épaule controlatérale

`Multi/Valeurs/Modules.Eligibilite` recharge
`PatientDatabase.mat` et évalue, pour l'épaule **controlatérale** (opposée
au côté analysé/opéré, `Database(i).Side`) de chaque patient, 3 critères
d'éligibilité comme épaule de référence asymptomatique :

1. ROM HT (Euler, DOF dépendant de la tâche : 3=Z flexion/extension pour
   ANALYTIC1, 1=X élévation/abduction pour ANALYTIC2 - voir
   Protocol01/Core/ComputeKinematics.m) > 150° sur ANALYTIC1 ou ANALYTIC2
   (PRE puis POST si PRE indisponible).
2. EVA moyen (4 tâches ANALYTIC) du côté controlatéral == 0 (PRE puis POST).
3. Aucune mention du côté controlatéral dans `Diagnosis`/`PlanedSurgery`/
   `PreviousSurgery` (recherche de mot-clé "droit"/"gauche" dans le texte
   libre - confirmé sur des données réelles que le côté y est toujours
   précisé), union PRE+POST.

Callable à tout moment, même patron que
`ComputeClinicalContributionsFromDatabase` :
`Modules.Eligibilite(DatabaseFile, ContralateralEligibilityFile, ResultsFolder)`.
Un critère vide (`''`) signale une donnée manquante (distinct de "Non") ;
`Eligible_Overall` reste vide tant qu'un critère est vide, sinon `Oui`
seulement si les 3 critères sont `Oui`. `Antecedents_Details` liste le(s)
champ(s) ayant déclenché un `Non`, pour vérification manuelle facile.

## Autre reporting : infos démographiques/cliniques patient

`Multi/Traitement/ComputePatientInfos.m` + `Multi/Traitement/ExportPatientInfos.m`
exportent, dans un 2e fichier Excel (`PatientInfosFile`), un résumé par
patient : ID (initiales), Genre/Latéralité (1/0), Age/Taille/Masse/IMC en
PRE/POST, et un score de douleur EVA (moyenne des 4 tâches ANALYTIC côté
atteint) écrit comme une vraie formule Excel cliquable. Si le côté atteint
n'a pas de donnée, la cellule se replie sur l'autre côté et est marquée en
orange + commentaire pour ne jamais être confondue avec une vraie mesure du
côté atteint.

## Ajouter un nouveau reporting

D'abord choisir où : est-ce que le calcul a besoin d'un état qui n'existe
que PENDANT le run C3D (ex: `c3dFiles`, comme `ComputeDataAvailability.m`),
ou seulement de valeurs déjà calculées dans `Trial` (`.Segment`, `.Joint`,
`.Euler`, `.rcycle`/`.lcycle`...) ? Dans le 2e cas (le plus courant),
préférer une fonction `Multi/Valeurs/ComputeXxxFromDatabase.m` (voir
`ComputeClinicalContributionsFromDatabase.m` comme modèle) : le calcul tourne en quelques
secondes sur toute la cohorte au lieu de re-router par `runProtocol01`/C3D,
et reste callable à tout moment sans rien relancer.

1. Écrire une fonction `ComputeMaMetrique(Trial)` qui retourne un
   struct/valeurs (voir la fonction locale `ComputeClinicalContributions`
   en bas de `ComputeClinicalContributionsFromDatabase.m` comme modèle : une entrée par côté,
   gestion des cas manquants avec `NaN`).
2. L'appeler pour chaque patient/condition :
   - Depuis `PatientDatabase.mat` : une fonction `Multi/Valeurs/ComputeMaMetriqueFromDatabase.m`
     (voir `ComputeClinicalContributionsFromDatabase.m` comme modèle) qui charge le `.mat` et
     boucle sur `Database(i).PRE.Trial`/`.POST.Trial`.
   - Depuis le run C3D live : dans `MAIN_MULTI.m`, juste après
     l'appel à `runProtocol01()`.
3. Ajouter les champs correspondants au struct accumulateur (`Results` ou
   équivalent, au début du script, dans les deux blocs d'initialisation NaN
   et de remplissage) — même logique PRE/POST côte à côte que pour HT/GH/ST/TX.
4. `struct2table(...)` reprend automatiquement les nouvelles colonnes, rien
   à changer côté export Excel.

Pas besoin de toucher à `runProtocol01.m` : le `Trial` qu'il retourne (et
donc celui sauvegardé dans `PatientDatabase.mat`) contient déjà toutes les
données cinématiques nécessaires à n'importe quelle nouvelle métrique.
