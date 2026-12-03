% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% License    :   Creative Commons Attribution-NonCommercial 4.0 International License
%                https://creativecommons.org/licenses/by-nc/4.0/legalcode
% Date       :   December 2026
% -------------------------------------------------------------------------
% Description:   Plans d'élévation utilisés par les patients pendant la
%                montée du bras (élévations sagittale et frontale, PRE et
%                POST), pour argumenter le projet MP1 Avatar. Cohorte de
%                Data_posture.xlsx (PostureDataFile), .mat complets du
%                projet (DatabaseFile). Détail : ElevationPlaneReporting.m.
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

%% Configuration
% MAIN_PlansElevation.m doit être l'onglet actif dans l'éditeur MATLAB quand
% une section est lancée seule.
Folder.toolbox = resolveToolboxFolder();
multi = fullfile(Folder.toolbox, 'Multi');
addpath(multi);
addpath(fullfile(multi, 'Valeurs'));
addpath(fullfile(multi, 'Outils'));
addpath(fullfile(multi, 'Analyses', 'F4_PostOp', 'MP1_Avatar'));
run(fullfile(multi, 'userCommands_Multi.m')); % DatabaseFile, PostureDataFile, ResultsFolder

% Dossiers du projet MP1 Avatar (OneDrive, chemins relatifs au profil
% Windows) : figures dans Results cohorts, Excel de toutes les données dans
% le dossier de données ; cache des axes dans Valeurs\MP1_Avatar du projet
OneDrivePhD     = fullfile(getenv('USERPROFILE'), 'OneDrive - Université de Genève', 'PhD Hugo');
MP1FigureFolder = fullfile(OneDrivePhD, '03_Education', '01_Master_projects', 'MP1_Avatar', 'Results cohorts');
MP1DataFolder   = fullfile(OneDrivePhD, '05_Ressources', '01_Data', '03_Education', 'MP1_Avatar');
MP1CacheFolder  = fullfile(ResultsFolder, 'MP1_Avatar');

%% Plans d'élévation pendant la montée
% Premier lancement : lit les .mat complets (environ 2 min 30), puis garde
% les axes de l'humérus et les dates dans Plans_elevation_axes.mat ;
% ensuite, seules les valeurs et les figures sont refaites (Reload = true
% pour relire les .mat). Repère : HT (humérus / thorax) ; Frames = {'HT',
% 'HG'} pour ajouter HG (gravité). Figures (PNG) : vue circulaire, par
% année, respect de la consigne (Targets : 90 deg sagittale, 0 deg
% frontale). NShoulders : [] pour toute la cohorte, N pour un échantillon.
PlansElevation = ElevationPlaneReporting(DatabaseFile, PostureDataFile, ...
    struct('OutputFolder', MP1CacheFolder, 'FigureFolder', MP1FigureFolder, 'ExcelFolder', MP1DataFolder, ...
    'Reload', false, 'NShoulders', []));

% =========================================================================
function toolboxFolder = resolveToolboxFolder()
% Chemin de Protocol01/ (5 niveaux au-dessus de ce script :
% Protocol01/Multi/Analyses/F4_PostOp/MP1_Avatar/MAIN_PlansElevation.m)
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
error('MAIN_PlansElevation:toolboxNotFound', ...
    'Protocol01/ introuvable : ouvrir MAIN_PlansElevation.m dans l''éditeur (onglet actif) ou lancer le script en entier.');
end
