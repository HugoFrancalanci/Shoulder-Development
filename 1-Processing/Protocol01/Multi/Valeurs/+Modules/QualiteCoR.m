% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Module « QualiteCoR » (paquet Modules) de l'étape 2 (Multi/PLAN_REFONTE.md,
%                phase 2) : code de l'ancienne ComputeCoRQualityFromDatabase.m
%                (en-tête de cette fonction pour le détail du calcul et des
%                sorties), coupé en deux sans changement :
%                  Modules.QualiteCoR.epaule(D, ...) : lignes d'une épaule (corps de la
%                    boucle sur la base), appelée par ComputeShoulderValues ;
%                  Modules.QualiteCoR.cohorte(P, ...) : sorties de la cohorte (calculs
%                    sur toutes les épaules, Excel, figures) à partir des
%                    parties concaténées (MergeParts).
%                Le nom du module est celui de la source dans resultats.csv.
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

classdef QualiteCoR
methods (Static)

    function P = epaule(D, ThresholdMM, Opts)
    % Lignes de résultats des épaules de D (struct Database d'un fichier,
    % une épaule en stockage par projet) : corps de l'ancienne boucle
    % de ComputeCoRQualityFromDatabase.m, sans changement
    if nargin < 2 || isempty(ThresholdMM), ThresholdMM = 30; end
    if nargin < 3 || isempty(Opts), Opts = struct(); end
    if ~isfield(Opts, 'AsymptomaticSelection'), Opts.AsymptomaticSelection = {}; end

    % -------------------------------------------------------------------------
    % BOUCLE PATIENTS (depuis Database, pas depuis PatientSelection/C3D)
    % -------------------------------------------------------------------------
    Results = struct('Numero', {}, 'PatientID', {}, 'Side', {}, ...
        'SCoRE_Residual_PRE_mean_mm', {}, 'SCoRE_Residual_PRE_max_mm', {}, 'SCoRE_Residual_PRE_nFrames', {}, ...
        'SCoRE_Residual_POST_mean_mm', {}, 'SCoRE_Residual_POST_max_mm', {}, 'SCoRE_Residual_POST_nFrames', {}, ...
        'ClusterRMS_Scapula_PRE_mm', {}, 'ClusterRMS_Humerus_PRE_mm', {}, ...
        'ClusterRMS_Scapula_POST_mm', {}, 'ClusterRMS_Humerus_POST_mm', {}, ...
        'Flag_PRE', {}, 'Flag_POST', {});

    % Épaules asymptomatiques (côté controlatéral, une seule session) - même
    % correspondance que ComputeClinicalContributionsFromDatabase.m
    AsymResults = struct('Numero', {}, 'PatientID', {}, 'Side', {}, 'Condition', {}, ...
        'SCoRE_Residual_mean_mm', {}, 'SCoRE_Residual_max_mm', {}, 'SCoRE_Residual_nFrames', {}, ...
        'ClusterRMS_Scapula_mm', {}, 'ClusterRMS_Humerus_mm', {}, 'Flag', {});

    conditions = {'PRE', 'POST'};
    sides      = {'R', 'L'};

    for iP = 1:numel(D)
        d = D(iP);
        if isempty(d.Numero)
            continue; % ligne pré-allouée jamais remplie (patient introuvable/erreur aux deux conditions)
        end

        for iS = 1:numel(sides)
            side = sides{iS};
            if ~ismember(side, d.Side), continue; end % côté non analysé pour ce patient

            ri = find([Results.Numero] == d.Numero & strcmp({Results.Side}, side), 1);
            if isempty(ri)
                ri = length(Results) + 1;
                Results(ri).Numero       = d.Numero;
                Results(ri).PatientID    = d.PatientID;
                Results(ri).Side         = side;
                Results(ri).SCoRE_Residual_PRE_mean_mm  = NaN; Results(ri).SCoRE_Residual_POST_mean_mm = NaN;
                Results(ri).SCoRE_Residual_PRE_max_mm   = NaN; Results(ri).SCoRE_Residual_POST_max_mm  = NaN;
                Results(ri).SCoRE_Residual_PRE_nFrames  = NaN; Results(ri).SCoRE_Residual_POST_nFrames = NaN;
                Results(ri).ClusterRMS_Scapula_PRE_mm   = NaN; Results(ri).ClusterRMS_Scapula_POST_mm  = NaN;
                Results(ri).ClusterRMS_Humerus_PRE_mm   = NaN; Results(ri).ClusterRMS_Humerus_POST_mm  = NaN;
                Results(ri).Flag_PRE  = '';
                Results(ri).Flag_POST = '';
            end

            for iC = 1:numel(conditions)
                condition = conditions{iC};
                if ~isfield(d, condition) || ~isstruct(d.(condition)) || ~isfield(d.(condition), 'Session')
                    continue; % cette condition n'a pas été traitée avec succès pour ce patient
                end
                Session = d.(condition).Session;
                if ~isstruct(Session) || ~isfield(Session, 'SCoRE') || ~isstruct(Session.SCoRE) || ~isfield(Session.SCoRE, side)
                    continue;
                end
                [residual_mm, residual_max, nFrames, scapulaRMS, humerusRMS, flag] = ...
                    readSCoRE(Session.SCoRE.(side), ThresholdMM);

                Results(ri).(['SCoRE_Residual_', condition, '_mean_mm'])    = residual_mm;
                Results(ri).(['SCoRE_Residual_', condition, '_max_mm'])     = residual_max;
                Results(ri).(['SCoRE_Residual_', condition, '_nFrames'])    = nFrames;
                Results(ri).(['ClusterRMS_Scapula_', condition, '_mm'])     = scapulaRMS;
                Results(ri).(['ClusterRMS_Humerus_', condition, '_mm'])     = humerusRMS;
                Results(ri).(['Flag_', condition]) = flag;
            end
        end

        % Épaule asymptomatique de ce patient (condition retenue seulement)
        for iC = 1:numel(conditions)
            condition = conditions{iC};
            if ~isfield(d, condition) || ~isstruct(d.(condition)) || ~isfield(d.(condition), 'Session')
                continue;
            end
            asymSide = findAsymptomaticSide(Opts.AsymptomaticSelection, d, condition);
            if isempty(asymSide), continue; end
            Session = d.(condition).Session;
            ai = length(AsymResults) + 1;
            AsymResults(ai).Numero    = d.Numero;
            AsymResults(ai).PatientID = d.PatientID;
            AsymResults(ai).Side      = asymSide;
            AsymResults(ai).Condition = condition;
            AsymResults(ai).SCoRE_Residual_mean_mm = NaN; AsymResults(ai).SCoRE_Residual_max_mm = NaN;
            AsymResults(ai).SCoRE_Residual_nFrames = NaN;
            AsymResults(ai).ClusterRMS_Scapula_mm  = NaN; AsymResults(ai).ClusterRMS_Humerus_mm = NaN;
            AsymResults(ai).Flag = '';
            if ~isstruct(Session) || ~isfield(Session, 'SCoRE') || ~isstruct(Session.SCoRE) || ~isfield(Session.SCoRE, asymSide)
                continue;
            end
            [AsymResults(ai).SCoRE_Residual_mean_mm, AsymResults(ai).SCoRE_Residual_max_mm, ...
             AsymResults(ai).SCoRE_Residual_nFrames, AsymResults(ai).ClusterRMS_Scapula_mm, ...
             AsymResults(ai).ClusterRMS_Humerus_mm, AsymResults(ai).Flag] = ...
                readSCoRE(Session.SCoRE.(asymSide), ThresholdMM);
        end
    end
    P = struct('nEpaules', numel(D), 'Results', {Results}, 'AsymResults', {AsymResults});
    end

    function [Results, AsymResults] = cohorte(P, OutputFile, ResultsFolder, ThresholdMM, Opts)
    % Toutes les épaules (P = parties des épaules concaténées, MergeParts) :
    % calculs de cohorte, Excel et figures de l'ancienne
    % ComputeCoRQualityFromDatabase.m, sans changement
    if nargin < 3, ResultsFolder = ''; end
    if nargin < 4 || isempty(ThresholdMM), ThresholdMM = 30; end
    if nargin < 5 || isempty(Opts), Opts = struct(); end
    if ~isfield(Opts, 'AsymptomaticSelection'), Opts.AsymptomaticSelection = {}; end

    % -------------------------------------------------------------------------
    % BOUCLE PATIENTS (depuis Database, pas depuis PatientSelection/C3D)
    % -------------------------------------------------------------------------
    Results = struct('Numero', {}, 'PatientID', {}, 'Side', {}, ...
        'SCoRE_Residual_PRE_mean_mm', {}, 'SCoRE_Residual_PRE_max_mm', {}, 'SCoRE_Residual_PRE_nFrames', {}, ...
        'SCoRE_Residual_POST_mean_mm', {}, 'SCoRE_Residual_POST_max_mm', {}, 'SCoRE_Residual_POST_nFrames', {}, ...
        'ClusterRMS_Scapula_PRE_mm', {}, 'ClusterRMS_Humerus_PRE_mm', {}, ...
        'ClusterRMS_Scapula_POST_mm', {}, 'ClusterRMS_Humerus_POST_mm', {}, ...
        'Flag_PRE', {}, 'Flag_POST', {});

    % Épaules asymptomatiques (côté controlatéral, une seule session) - même
    % correspondance que ComputeClinicalContributionsFromDatabase.m
    AsymResults = struct('Numero', {}, 'PatientID', {}, 'Side', {}, 'Condition', {}, ...
        'SCoRE_Residual_mean_mm', {}, 'SCoRE_Residual_max_mm', {}, 'SCoRE_Residual_nFrames', {}, ...
        'ClusterRMS_Scapula_mm', {}, 'ClusterRMS_Humerus_mm', {}, 'Flag', {});

    conditions = {'PRE', 'POST'};
    sides      = {'R', 'L'};

    Results = P.Results;
    AsymResults = P.AsymResults;
    totalPatients = P.nEpaules; %#ok<NASGU>
    disp(['Patients dans la base : ', num2str(totalPatients)]);
    if ~isempty(Opts.AsymptomaticSelection)
        disp(['Épaules asymptomatiques retrouvées : ', num2str(numel(AsymResults)), ...
              ' / ', num2str(size(Opts.AsymptomaticSelection, 1))]);
    end

    % -------------------------------------------------------------------------
    % EXPORT EXCEL
    % -------------------------------------------------------------------------
    if ~isempty(Results)
        T = struct2table(Results);
        if isfile(OutputFile), delete(OutputFile); end
        writetable(T, OutputFile, 'Sheet', 'CoR_Quality');
        if ~isempty(AsymResults)
            writetable(struct2table(AsymResults), OutputFile, 'Sheet', 'CoR_Asymptomatic');
        end
        disp(' ');
        disp(['Excel exporté : ', OutputFile]);
        nFlagged = sum(strcmp({Results.Flag_PRE}, 'A verifier')) + sum(strcmp({Results.Flag_POST}, 'A verifier'));
        disp([num2str(nFlagged), ' ligne(s) PRE/POST flaguee(s) au-dessus de ', num2str(ThresholdMM), 'mm (residu moyen).']);
        if ~isempty(AsymResults)
            disp([num2str(sum(strcmp({AsymResults.Flag}, 'A verifier'))), ' épaule(s) asymptomatique(s) flaguée(s) au-dessus de ', ...
                  num2str(ThresholdMM), 'mm (residu moyen).']);
        end
    else
        disp(' ');
        disp('Aucune donnée à exporter.');
    end

    PlotCoRQuality(Results, ThresholdMM);

    if ~isempty(ResultsFolder) && isfolder(ResultsFolder)
        cd(ResultsFolder);
    end

    end

end
end

% =========================================================================
%  LECTURE SCoRE D'UN COTE (Session.SCoRE.R/.L)
% =========================================================================
function [residual_mm, residual_max, nFrames, scapulaRMS, humerusRMS, flag] = readSCoRE(SC, ThresholdMM)
residual_mm = NaN; residual_max = NaN; nFrames = 0;
if isfield(SC, 'residual_mm') && ~isempty(SC.residual_mm)
    residual_mm  = mean(SC.residual_mm, 'omitnan');
    residual_max = max(SC.residual_mm, [], 'omitnan');
    nFrames      = sum(~isnan(SC.residual_mm));
end

scapulaRMS = NaN; humerusRMS = NaN;
if isfield(SC, 'clusterRMS') && isstruct(SC.clusterRMS)
    if isfield(SC.clusterRMS, 'scapula_mm'), scapulaRMS = SC.clusterRMS.scapula_mm; end
    if isfield(SC.clusterRMS, 'humerus_mm'), humerusRMS = SC.clusterRMS.humerus_mm; end
end

if isnan(residual_mm)
    flag = '';
elseif residual_mm > ThresholdMM
    flag = 'A verifier';
else
    flag = 'OK';
end
end

% =========================================================================
%  EPAULE ASYMPTOMATIQUE (voir AsymptomaticSelection, userCommands_Multi.m)
% =========================================================================
% Côté asymptomatique ('R'/'L') du patient d pour cette condition, '' si
% aucun. Même règle que dans ComputeClinicalContributionsFromDatabase.m.
function asymSide = findAsymptomaticSide(AsymSel, d, condition)
asymSide = '';
for k = 1:size(AsymSel, 1)
    if ~strcmp(num2str(AsymSel{k, 1}), num2str(d.PatientID)), continue; end
    if ~strcmp(AsymSel{k, 3}, condition), continue; end
    if ismember(AsymSel{k, 2}, d.Side), continue; end
    [~, sessName] = fileparts(d.(condition).Date);
    if ~startsWith(sessName, AsymSel{k, 4}), continue; end
    asymSide = AsymSel{k, 2};
    return;
end
end


% =========================================================================
%  GRAPHE DIAGNOSTIC (résidu SCoRE trié, PRE vs POST, seuil visible)
% =========================================================================
%
% Bar chart : une barre par ligne patient/côté, triée par résidu moyen
% décroissant (max des deux conditions PRE/POST, pour faire remonter les
% pires cas en premier peu importe la condition). PRE en rouge, POST en
% bleu, barres groupées côte à côte. Ligne pointillée horizontale au seuil
% ThresholdMM. Les patients au-dessus du seuil sont étiquetés en x
% (PatientID-Côté) pour identification directe ; les autres restent
% numériques pour ne pas surcharger l'axe.
%
% Inputs  : Results (struct array, voir ComputeCoRQualityFromDatabase)
%           ThresholdMM (double)
% Outputs : 1 figure, 1 axe
function PlotCoRQuality(Results, ThresholdMM)

if isempty(Results)
    disp('PlotCoRQuality: no data to plot.');
    return;
end

pre  = [Results.SCoRE_Residual_PRE_mean_mm];
post = [Results.SCoRE_Residual_POST_mean_mm];
worst = max(pre, post, 'omitnan');

[~, order] = sort(worst, 'descend', 'MissingPlacement', 'last');
pre  = pre(order);
post = post(order);
Results = Results(order);

labels = arrayfun(@(r) [patientIDStr(r.PatientID), '-', r.Side], Results, 'UniformOutput', false);

figure('Name', 'Qualité CoR (SCoRE) — résidu moyen PRE vs POST', 'Color', 'w');
b = bar([pre(:), post(:)], 'grouped');
b(1).FaceColor = [0.8500 0.3250 0.0980]; % red = PRE
b(2).FaceColor = [0 0.4470 0.7410];      % blue = POST

hold on;
yline(ThresholdMM, '--k', ['Seuil ', num2str(ThresholdMM), ' mm'], 'LabelHorizontalAlignment', 'left');
hold off;

set(gca, 'XTick', 1:numel(labels), 'XTickLabel', labels, 'XTickLabelRotation', 90);
ylabel('Résidu SCoRE moyen (mm)');
title('Qualité de reconstruction du CoR (SCoRE) — triée par pire cas');
legend({'PRE', 'POST'}, 'Location', 'best');
box on;

end

function s = patientIDStr(pid)
% PatientID peut être numérique ou char selon la source (PatientSelection) -
% conversion défensive pour l'étiquette du graphe.
if isnumeric(pid)
    s = num2str(pid);
else
    s = char(pid);
end
end
