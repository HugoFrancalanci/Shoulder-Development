% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Module « SHR » (paquet Modules) de l'étape 2 : rythme
%                scapulohuméral de chaque épaule pour le registre, facteur 5
%                (PLAN_FACTEURS.md, phase 3, 29.11.2026). Seule la méthode de
%                Robert-Lachaine et al. (2015) entre dans le registre : celle
%                de Core/SHR/ComputeSHR.m, calculée à l'étape 1 pour chaque
%                cycle des élévations (contributions articulaires 3D,
%                séquence YXY, GH = HT - ST, SHR = GH / ST, polynôme d'ordre 3
%                entre 30 et 90 deg de HT) et gardée dans Trial.SHR du .mat
%                complet de l'épaule (cycles.mat ne la garde pas). Les autres
%                formules de la scoping review (familles A, B, C) restent des
%                analyses du projet TPC2 (Analyses/F5_SHR/TPC2_SHR).
%                Cycle : le cycle retenu des autres familles (BestCycle.select
%                sur les angles de cycles.mat).
%                Tâches : ANALYTIC1 (flexion) et ANALYTIC2 (abduction), PRE et
%                POST, côté de l'épaule.
%                  Modules.SHR.epaule(D, Fichier) : lignes d'une épaule (D lu
%                    dans cycles.mat, Fichier = son chemin ; le .mat complet
%                    du même dossier est lu pour Trial.SHR) ;
%                  Modules.SHR.cohorte(P) : lignes de toutes les épaules
%                    (parties concaténées, MergeParts) pour ExportRegistre.
%                Une ligne par épaule, tâche et examen (champ Condition) :
%                SHR_montee_30_90 et SHR_descente_30_90 (moyenne de la courbe
%                de SHR ajustée entre 30 et 90 deg de HT, montée puis
%                descente du bras), HT_debut_ et HT_fin_montee_30_90,
%                HT_debut_ et HT_fin_descente_30_90 (deg : premier et
%                dernier angle HT de la grille 30 à 90 deg où la courbe
%                existe ; interpoly3 ne la prolonge pas au-delà des images
%                mesurées, donc fin < 90 si le bras n'atteint pas 90 deg, ou
%                de 1 à 3 deg sous 90 selon l'échantillonnage du cycle ;
%                ajouté le 09.12.2026), Cycle (cycle retenu).
%                Le nom du module est celui de la source dans resultats.csv.
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

classdef SHR
methods (Static)

    function P = epaule(D, Fichier)
    % Lignes de SHR (Robert-Lachaine) des épaules de D
    taches  = {'ANALYTIC1', 'ANALYTIC2'};
    conds   = {'PRE', 'POST'};
    sideDef = struct('side', {'R', 'L'}, 'iSHR', {1, 2}, 'cycField', {'rcycle', 'lcycle'});
    C = completDe(Fichier);
    lignes = {};
    for iP = 1:numel(D)
        d = D(iP);
        if isempty(d.Numero), continue; end
        c = trouver(C, d);
        for iC = 1:numel(conds)
            f = conds{iC};
            if ~isfield(d, f) || ~isstruct(d.(f)) || ~isfield(d.(f), 'Trial'), continue; end
            for iT = 1:numel(taches)
                task = taches{iT};
                t = essai(d.(f).Trial, task);
                if isempty(t), continue; end
                for iS = 1:numel(sideDef)
                    s = sideDef(iS);
                    if ~ismember(s.side, d.Side), continue; end   % côté de l'épaule seulement
                    sel = BestCycle.select(t, task, s.side);
                    tc = [];
                    if ~isempty(c) && isfield(c, f) && isstruct(c.(f)) && isfield(c.(f), 'Trial')
                        tc = essai(c.(f).Trial, task);
                    end
                    r = struct('Numero', d.Numero, 'PatientID', d.PatientID, 'Side', s.side, 'Task', task, ...
                        'Condition', f, 'Cycle', sel.idx, ...
                        'SHR_montee_30_90', valeur(tc, s, 1, sel.idx), 'SHR_descente_30_90', valeur(tc, s, 2, sel.idx), ...
                        'HT_debut_montee_30_90', borne(tc, s, 1, sel.idx, 'debut'), ...
                        'HT_fin_montee_30_90', borne(tc, s, 1, sel.idx, 'fin'), ...
                        'HT_debut_descente_30_90', borne(tc, s, 2, sel.idx, 'debut'), ...
                        'HT_fin_descente_30_90', borne(tc, s, 2, sel.idx, 'fin'));
                    if isnan(r.SHR_montee_30_90) && isnan(r.SHR_descente_30_90), continue; end
                    lignes{end + 1} = r; %#ok<AGROW>
                end
            end
        end
    end
    if isempty(lignes)
        Results = struct('Numero', {}, 'PatientID', {}, 'Side', {}, 'Task', {}, 'Condition', {});
    else
        Results = [lignes{:}];
    end
    P = struct('nEpaules', numel(D), 'Results', {Results});
    end

    function Results = cohorte(P)
    % Toutes les épaules (P = parties concaténées, MergeParts)
    Results = P.Results;
    fprintf('SHR (Robert-Lachaine) : %d lignes épaule x tâche x examen\n', numel(Results));
    end

end
end

% Database du .mat complet du dossier de Fichier (cycles.mat), [] s'il manque
function C = completDe(Fichier)
C = [];
dossier = fileparts(Fichier);
m = dir(fullfile(dossier, '*.mat'));
m = m(~ismember(lower({m.name}), {'cycles.mat', 'valeurs.mat'}));
if isempty(m), return; end
S = load(fullfile(dossier, m(1).name), 'Database');
C = S.Database;
end

% Épaule de D dans le .mat complet (même numéro, sinon la seule)
function c = trouver(C, d)
c = [];
if isempty(C), return; end
k = find(arrayfun(@(x) isequal(x.Numero, d.Numero), C), 1);
if isempty(k) && numel(C) == 1, k = 1; end
if ~isempty(k), c = C(k); end
end

% Essai d'une tâche (première correspondance, comme les autres modules)
function t = essai(Trial, task)
t = [];
k = find(arrayfun(@(x) contains(x.task, task), Trial), 1);
if ~isempty(k), t = Trial(k); end
end

% SHR moyen (ComputeSHR : SHR_mean, 1 = montée, 2 = descente) du cycle idx
function v = valeur(t, s, phase, idx)
v = NaN;
if isempty(t) || isnan(idx) || ~isfield(t, 'SHR') || numel(t.SHR) < s.iSHR, return; end
S = t.SHR(s.iSHR);
if ~isfield(S, 'SHR_mean') || numel(S.SHR_mean) < phase || ~isfield(S.SHR_mean(phase), s.cycField), return; end
x = S.SHR_mean(phase).(s.cycField);
if isempty(x) || numel(x) < idx, return; end
v = double(x(idx));
end

% Premier ('debut') ou dernier ('fin') angle HT (deg) de la grille 30 à 90
% deg où la courbe de SHR ajustée existe (Trial.SHR.SHR_curve, NaN hors des
% images mesurées) ; grille lue dans Trial.SHR.theta_HT (30:90 sinon)
function v = borne(t, s, phase, idx, cote)
v = NaN;
if isempty(t) || isnan(idx) || ~isfield(t, 'SHR') || numel(t.SHR) < s.iSHR, return; end
S = t.SHR(s.iSHR);
if ~isfield(S, 'SHR_curve') || numel(S.SHR_curve) < phase || ~isfield(S.SHR_curve(phase), s.cycField), return; end
y = S.SHR_curve(phase).(s.cycField);
if isempty(y) || size(y, 4) < idx, return; end
y = squeeze(y(1, 1, :, idx));
x = (30:90)';
if isfield(S, 'theta_HT') && numel(S.theta_HT) >= phase && isfield(S.theta_HT(phase), s.cycField)
    g = S.theta_HT(phase).(s.cycField);
    if size(g, 4) >= idx && size(g, 3) == numel(y), x = squeeze(g(1, 1, :, idx)); end
end
k = find(~isnan(y));
if isempty(k), return; end
if strcmp(cote, 'debut'), v = x(k(1)); else, v = x(k(end)); end
end
