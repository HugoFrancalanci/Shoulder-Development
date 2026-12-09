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
% Description:   Analyse de la méthode du SHR (projet TPC2_SHR, abstract
%                ISB), hors du pipeline multi-patients (ancienne section
%                « SHR methodology analysis » de MAIN_MULTI_Protocol_01.m,
%                inchangée). Courbes HT, GH, ST point par point (PRE et POST,
%                cycle retenu, 101 points) : SHR_Curves.xlsx écrit par le
%                registre dans SHRDataFolder pour les épaules du projet
%                TPC2_SHR (aucune relecture des .mat). Contrôle depuis les
%                .mat (quelques minutes) :
%                  ExportSHRCurvesFromDatabase(DatabaseFile, PostureDataFile, SHRCurvesOutputFile)
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

%% Configuration
% MAIN_TPC2.m doit être l'onglet actif dans l'éditeur MATLAB quand une
% section est lancée seule.
Folder.toolbox = resolveToolboxFolder();
multi = fullfile(Folder.toolbox, 'Multi');
addpath(multi);
addpath(fullfile(multi, 'Valeurs'));
addpath(fullfile(multi, 'Outils'));
addpath(fullfile(multi, 'Analyses', 'F5_SHR', 'TPC2_SHR'));
run(fullfile(multi, 'userCommands_Multi.m')); % SHRDataFolder, SHRFigureFolder

%% Abstract : POST, trois familles x trois formats de reporting
% Familles A GH:ST, B TH:ST, C TH:GH at peak ; overall mean ratio, discrete
% ratio (tranches de 30 deg), continuous contribution (courbe cumulée) ;
% abduction, POST ; courbes lues dans SHRDataFolder (rien n'y est écrit),
% SHR_Reporting_POST.xlsx dans SHRTableFolder, figures dans SHRFigureFolder
% (décembre 2026 ; la comparaison PRE / POST préliminaire, TestSHRFormulas,
% a été supprimée le 02.12.2026)
SHRReporting = SHRReportingPost(SHRDataFolder, struct('FigureFolder', SHRFigureFolder, ...
    'OutputFolder', SHRTableFolder));

% =========================================================================
function toolboxFolder = resolveToolboxFolder()
% Chemin de Protocol01/ (5 niveaux au-dessus de ce script :
% Protocol01/Multi/Analyses/F5_SHR/TPC2_SHR/MAIN_TPC2.m, analyses rangées par
% facteur depuis le 29.11.2026, PLAN_FACTEURS.md phase 4)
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
error('MAIN_TPC2:toolboxNotFound', ...
    'Protocol01/ introuvable : ouvrir MAIN_TPC2.m dans l''éditeur (onglet actif) ou lancer le script en entier.');
end
