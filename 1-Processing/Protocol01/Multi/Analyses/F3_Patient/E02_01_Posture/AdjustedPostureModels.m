% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   December 2026
% -------------------------------------------------------------------------
% Description:   Analyse de sensibilité de H2 et H3 : régressions
%                linéaires multiples de l'amplitude HG (H2, Figure 5) et
%                du ln(SHR) (H3, Figure 6) sur chaque posture PRE,
%                ajustées comme l'article de F. Moissenet (2026), modèles
%                emboîtés (ordre revu le 15.12.2026 à la demande de
%                F. Moissenet : l'ajustement propre au POST vient en
%                dernier pour que M1 et M2 soient emboîtés en PRE aussi) :
%                  M0  posture seule (Figure 5)
%                  M1  M0 + âge, genre, IMC (séance PRE)
%                  M2  M1 + douleur PRE de la tâche (EVA)
%                  M3  M2 + amplitude HG PRE de la même tâche (colonnes
%                      POST seulement : en PRE c'est la variable expliquée
%                      de H2)
%                Mêmes postures et mêmes colonnes que la Figure 5 (4 postures
%                x flexion, abduction x PRE, POST). Échantillon commun à M0
%                à M3 dans chaque colonne : épaules avec les 4 postures,
%                l'amplitude HG de la colonne, l'amplitude HG PRE (colonnes
%                POST), l'âge, le genre, l'IMC et la douleur PRE de la tâche.
%                Pour la posture : B (deg/deg) avec IC 95 %, r de Pearson
%                (M0) ou r partiel (M1 à M3, t / racine(t² + ddl)), p et p
%                de Holm sur les associations de chaque modèle (16, 8 pour
%                M3), comme la Figure 5. Contrôle dans la console : p de
%                Holm avec erreurs types HC3 (conclusions modifiées).
%                H3 (15.12.2026) : mêmes épaules que la Figure 6 (courbe
%                de SHR jusqu'à 90 deg de HT, SHR > 0) avec les
%                covariables, mêmes modèles M0 à M3 que H2 (M3 = amplitude
%                HG PRE et non SHR PRE, disponible chez 48 et 43 épaules
%                POST seulement) ; B exprimé en % de variation du SHR par
%                degré, 100 (exp(B) - 1), avec IC 95 % ; Holm sur les
%                associations de chaque modèle (16, 8 pour M3).
%                Tableaux dans la console (Tables S3 et S4 du matériel
%                supplémentaire) ; figures tracées par PlotArticleFigures
%                (Figures 5 et 6, une matrice par modèle).
% -------------------------------------------------------------------------
% Inputs  : DataFile (char) chemin vers Data_posture.xlsx (fichier du
%           registre avec le domaine Patient et la douleur par tâche)
% Outputs : Adj      (table) H2, une ligne par modèle, posture et colonne :
%                    modèle, posture, tâche, groupe, n, B, IC 95 %, r, p,
%                    p de Holm, p de Holm HC3
%           AdjSHR   (table) H3, mêmes colonnes avec la variation du SHR
%                    (% par degré) et son IC 95 % à la place de B
% -------------------------------------------------------------------------
% Dependencies : PostureUtils, ReadPostureSheet
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function [Adj, AdjSHR] = AdjustedPostureModels(DataFile)

U = PostureUtils;
D = U.defs();
grp = {'PRE', 'POST'};
P    = U.readSheet(DataFile, 'Posture');
numP = U.getCol(P, 'Numero');
K    = U.readSheet(DataFile, 'Cinematique');
C    = U.readSheet(DataFile, 'Patient');
stCol = {'Inclinaison_thoracique_Pre_Calibration3', 'Protraction_scapulaire_Pre', ...
         'Rotation_mediale_scapulaire_Pre', 'Bascule_anterieure_scapulaire_Pre'};
stLabel = {'Standing thoracic inclination', 'Protraction', 'Medial rotation', 'Anterior tilt'};
X = cell2mat(cellfun(@(c) U.getCol(P, c), stCol(:), 'UniformOutput', false));   % 4 x n
socio = [U.alignCol(C, 'Age_Pre', numP); U.alignCol(C, 'Femme', numP); U.alignCol(C, 'IMC_Pre', numP)];
modeles = {'M0', 'M1', 'M2', 'M3'};

colTask = [1 2 1 2]; colGrp = [1 1 2 2];
rows = cell(0, 12);
for c = 1:4
    td = D.task(colTask(c)); g = colGrp(c);
    y     = U.alignCol(K, sprintf('%s_ROM_Humerogravitaire%s', td.key, D.grpSuffix{g}), numP);
    hgPre = U.alignCol(K, sprintf('%s_ROM_Humerogravitaire_Pre', td.key), numP);
    eva   = U.alignCol(C, sprintf('EVA_%s_Pre', td.key), numP);
    [covars, ok] = modelCovars(g, hgPre, socio, eva);
    v = ~isnan(y) & all(~isnan(X), 1) & ok;
    for m = 1:4
        if m == 4 && g == 1, continue; end   % M3 sans objet en PRE
        for k = 1:4
            r = fitPosture(y(v)', [X(k, v)', covars{m}(v, :)]);
            rows(end + 1, :) = {modeles{m}, stLabel{k}, td.label, grp{g}, r.n, r.b, r.lo, r.hi, ...
                r.r, r.p, NaN, r.pHC3}; %#ok<AGROW>
        end
    end
end
Adj = holmTable(rows, {'Model', 'Posture', 'Task', 'Group', 'n', 'B', 'B_CI95_low', 'B_CI95_high', ...
    'r', 'p', 'p_Holm', 'p_Holm_HC3'}, U);
fprintf(['\nModèles ajustés de H2 (amplitude HG ~ posture PRE ; M1 + âge, genre, IMC, M2 + douleur PRE de la ', ...
         'tâche, M3 + amplitude HG PRE) : B (deg/deg, IC 95 %%), r de Pearson (M0) ou partiel, p de Holm par modèle :\n']);
disp(Adj);
change = (Adj.p_Holm < 0.05) ~= (Adj.p_Holm_HC3 < 0.05);
fprintf('Conclusions de Holm modifiées par HC3 : %d sur %d associations\n', nnz(change), height(Adj));

% ---------- H3 : ln(SHR) ~ posture PRE, modèles M0 à M3 ----------
SHRFinMin = 87;   % deg : courbe de SHR jusqu'à 90 deg de HT, à une image près (Figure 6)
pct = @(b) 100 * (exp(b) - 1);
shrCols = {};
for td = D.task
    for g = 1:2
        shrCols = [shrCols, {sprintf('%s_SHR_montee%s', td.key, D.grpSuffix{g}), ...
                             sprintf('%s_SHR_fin%s', td.key, D.grpSuffix{g})}]; %#ok<AGROW>
    end
end
manque = shrCols(~cellfun(@(c) U.hasCol(K, c), shrCols));
if ~isempty(manque)
    warning('AdjustedPostureModels:SHR', ['Modèles de H3 non calculés : colonnes absentes de Data_posture (%s). ', ...
        'Ajouter le SHR (source SHR) au fichier du registre puis regénérer Data_posture.'], strjoin(manque, ', '));
    AdjSHR = table();
    return
end
rows = cell(0, 12);
for c = 1:4
    td = D.task(colTask(c)); g = colGrp(c);
    shr = U.alignCol(K, sprintf('%s_SHR_montee%s', td.key, D.grpSuffix{g}), numP);
    fin = U.alignCol(K, sprintf('%s_SHR_fin%s', td.key, D.grpSuffix{g}), numP);
    hgPre = U.alignCol(K, sprintf('%s_ROM_Humerogravitaire_Pre', td.key), numP);
    eva = U.alignCol(C, sprintf('EVA_%s_Pre', td.key), numP);
    [covars, ok] = modelCovars(g, hgPre, socio, eva);   % mêmes covariables que H2
    v = fin >= SHRFinMin & shr > 0 & all(~isnan(X), 1) & ok;
    y = log(shr(v))';
    for m = 1:4
        if m == 4 && g == 1, continue; end   % M3 en POST seulement, comme H2
        for k = 1:4
            r = fitPosture(y, [X(k, v)', covars{m}(v, :)]);
            rows(end + 1, :) = {modeles{m}, stLabel{k}, td.label, grp{g}, r.n, pct(r.b), ...
                pct(r.lo), pct(r.hi), r.r, r.p, NaN, r.pHC3}; %#ok<AGROW>
        end
    end
end
AdjSHR = holmTable(rows, {'Model', 'Posture', 'Task', 'Group', 'n', 'Change_pct', 'Change_pct_CI95_low', ...
    'Change_pct_CI95_high', 'r', 'p', 'p_Holm', 'p_Holm_HC3'}, U);
fprintf(['\nModèles ajustés de H3 (ln(SHR) ~ posture PRE ; M1 + âge, genre, IMC, M2 + douleur PRE de la ', ...
         'tâche, M3 + amplitude HG PRE) : ', ...
         'variation du SHR (%% par degré, IC 95 %%), r de Pearson (M0) ou partiel, p de Holm par modèle :\n']);
disp(AdjSHR);
change = (AdjSHR.p_Holm < 0.05) ~= (AdjSHR.p_Holm_HC3 < 0.05);
fprintf('Conclusions de Holm modifiées par HC3 : %d sur %d associations\n', nnz(change), height(AdjSHR));
end

% =========================================================================
% Covariables de M0 à M3 (colonnes), cumulées comme chez Moissenet : M1 +
% âge, genre, IMC, M2 + douleur PRE de la tâche, M3 + amplitude HG PRE de
% la même tâche (colonnes POST seulement, g = 2 ; sans objet en PRE) ; ok =
% épaules ayant toutes ces covariables
function [covars, ok] = modelCovars(g, hgPre, socio, eva)
n = numel(hgPre);
if g == 2, pre = hgPre(:); else, pre = zeros(n, 0); end
covars = {zeros(n, 0), socio', [socio', eva(:)], [socio', eva(:), pre]};
ok = all(~isnan([socio; eva]), 1) & (g == 1 | ~isnan(hgPre));
end

% Holm par modèle, sur toutes ses associations (colonne 10 = p, 12 = p
% HC3), puis table
function T = holmTable(rows, names, U)
for m = unique(rows(:, 1))'
    fam = find(strcmp(rows(:, 1), m{1}));
    rows(fam, 11) = num2cell(U.holm(cell2mat(rows(fam, 10))));
    rows(fam, 12) = num2cell(U.holm(cell2mat(rows(fam, 12))));
end
T = cell2table(rows, 'VariableNames', names);
end

% =========================================================================
% Régression y ~ 1 + Z, coefficient de la première colonne de Z (posture) :
% B, IC 95 %, r partiel (r de Pearson sans covariable), p classique et HC3
function r = fitPosture(y, Z)
A = [ones(numel(y), 1), Z];
n = numel(y); df = n - size(A, 2);
AtAi = (A' * A) \ eye(size(A, 2));
B = A \ y; e = y - A * B;
h = sum((A * AtAi) .* A, 2);                                % leviers
se  = sqrt(e' * e / df * AtAi(2, 2));
V3  = AtAi * (A' * (A .* (e.^2 ./ (1 - h).^2))) * AtAi;     % HC3
t = B(2) / se; tc = PostureUtils.tInv975(df);
r.n = n; r.b = B(2); r.lo = B(2) - tc * se; r.hi = B(2) + tc * se;
r.r = t / sqrt(t^2 + df);
r.p = PostureUtils.tPval(t, df);
r.pHC3 = PostureUtils.tPval(B(2) / sqrt(V3(2, 2)), df);
end
