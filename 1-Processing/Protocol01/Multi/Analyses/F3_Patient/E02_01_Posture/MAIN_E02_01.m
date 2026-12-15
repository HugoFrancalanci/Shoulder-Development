% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
%                https://www.unige.ch/medecine/chiru/en/research-groups/nicolas-holzer-et-florent-moissenet
% License    :   Creative Commons Attribution-NonCommercial 4.0 International License
%                https://creativecommons.org/licenses/by-nc/4.0/legalcode
% Source code:   To be defined
% Reference  :   To be defined
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Analyses de l'article E02_01_Posture, hors du pipeline
%                multi-patients (anciennes sections « Article E02_01_Posture »
%                de MAIN_MULTI_Protocol_01.m, inchangées). Données :
%                PostureDataFile (Data_posture.xlsx, généré par le registre,
%                projet E02_01) ; PlotMeanCurvesFromDatabase relit encore les
%                .mat du projet (DatabaseFile). Chemins et sorties :
%                userCommands_Multi.m.
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

%% Configuration
% MAIN_E02_01.m doit être l'onglet actif dans l'éditeur MATLAB quand une
% section est lancée seule.
Folder.toolbox = resolveToolboxFolder();
Folder.deps    = fullfile(fileparts(Folder.toolbox), 'dependencies');
multi = fullfile(Folder.toolbox, 'Multi');
addpath(multi);
addpath(fullfile(multi, 'Traitement'));
addpath(fullfile(multi, 'Valeurs'));
addpath(fullfile(multi, 'Outils'));
addpath(fullfile(multi, 'Analyses', 'F3_Patient', 'E02_01_Posture'));
run(fullfile(multi, 'userCommands_Multi.m')); % PostureDataFile, sorties, DatabaseFile, PatientSelection, DataFolder

%% H2 : posture PRE x élévation (HT, HG), 48 corrélations
CorrelatePostureROM(PostureDataFile, CorrelationROMOutputFile);

%% H1 : contribution du thorax (mouvement au pic, amplitude, vérification HG moins HT)
AnalyseThoraxContribution(PostureDataFile, CorrelationROMOutputFile);

%% Analyses secondaires : Moroder vs 2024, inclinaison x SIR, assis vs debout, HG moins HT vs posture
PostureSecondaryAnalyses(PostureDataFile, CorrelationROMOutputFile);

%% Inclinaison thoracique : stratification (vs Moroder) et seuil critique
InclinationClassification(PostureDataFile, InclinationOutputFile);

%% Courbes moyennes HG, HT, GH, ST, thorax : rTSA PRE, POST et épaules saines
MeanCurves = PlotMeanCurvesFromDatabase(DatabaseFile, PostureDataFile);

%% Épaules asymptomatiques controlatérales vs rTSA
AsymptomaticComparison(PostureDataFile, AsymptomaticOutputFile);

%% Illustrations des mesures (inclinaison, SIR, HG et HT) sur un patient réel
IllustrationInfo = PlotMeasureIllustrations(Folder, PatientSelection, DataFolder, PostureDataFile, ...
    IllustrationFolder, 152);

%% Figures de l'article
% Format JSES, une par fichier, flexion et abduction ; toutes les
% comparaisons sur l'amplitude (max moins min) ; Figure 3 = comparaison
% appariée PRE / POST (table PairedChanges)
% Figures 5 et 6 = modèles ajustés comme Moissenet (2026), M0 à M3 pour H2
% (AdjustedModels) et pour H3 (AdjustedModelsSHR), calculés par
% AdjustedPostureModels ; Tables S3 et S4 du matériel supplémentaire
[ArticleFigures, ThoracicShare, ThoracicDecomp, AdjustedModels, AdjustedModelsSHR, PairedChanges] = ...
    PlotArticleFigures(PostureDataFile, ArticleFigureFolder);

%% Vérification des régressions de l'article (résidus, erreurs types HC3)
% Mêmes échantillons que les figures ; Table S2 du matériel supplémentaire
RegressionChecks = CheckRegressionAssumptions(PostureDataFile);

% =========================================================================
function toolboxFolder = resolveToolboxFolder()
% Chemin de Protocol01/ (5 niveaux au-dessus de ce script :
% Protocol01/Multi/Analyses/F3_Patient/E02_01_Posture/MAIN_E02_01.m, analyses
% rangées par facteur depuis le 29.11.2026, PLAN_FACTEURS.md phase 4)
remonter = @(f) fileparts(fileparts(fileparts(fileparts(fileparts(f)))));
candidate = remonter(mfilename('fullpath'));
if isfolder(fullfile(candidate, 'Multi', 'Valeurs'))
    toolboxFolder = candidate;
    return;
end
try
    candidate = remonter(matlab.desktop.editor.getActiveFilename());
    if isfolder(fullfile(candidate, 'Multi', 'Valeurs'))
        toolboxFolder = candidate;
        return;
    end
catch
end
error('MAIN_E02_01:toolboxNotFound', ...
    'Protocol01/ introuvable : ouvrir MAIN_E02_01.m dans l''éditeur (onglet actif) ou lancer le script en entier.');
end
