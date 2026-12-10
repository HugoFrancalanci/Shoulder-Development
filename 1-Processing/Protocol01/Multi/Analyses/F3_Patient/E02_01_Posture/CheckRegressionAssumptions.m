% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   December 2026
% -------------------------------------------------------------------------
% Description:   Vérification des régressions de l'article (Méthodes 2.5),
%                mêmes échantillons et mêmes colonnes que PlotArticleFigures :
%                - H1 (Fig5) : HG ~ HT + thorax flexion / extension + thorax
%                  inclinaison latérale, par tâche et groupe
%                - H2 (Fig7) : HG ~ chaque posture PRE, 16 associations
%                - H3 (Fig8) : ln(SHR) ~ chaque posture PRE, 16 associations
%                Pour chaque modèle et chaque coefficient : p classique et p
%                avec erreurs types robustes HC3 (MacKinnon et White 1985),
%                Holm sur les 16 associations de H2 et de H3 séparément ;
%                résidus : asymétrie, Jarque-Bera (normalité), Breusch-Pagan
%                version de Koenker (homoscédasticité), distance de Cook max.
%                Pas de figure ; tableau dans la console.
% -------------------------------------------------------------------------
% Inputs  : DataFile  (char) chemin vers Data_posture.xlsx
% Outputs : Check     (table) une ligne par coefficient testé : hypothèse,
%                     tâche, groupe, prédicteur, n, B, p, p HC3, p de Holm,
%                     p de Holm HC3 (NaN pour H1), asymétrie des résidus,
%                     p de Jarque-Bera, p de Breusch-Pagan, Cook max
% -------------------------------------------------------------------------
% Dependencies : PostureUtils
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function Check = CheckRegressionAssumptions(DataFile)

U = PostureUtils;
D = U.defs();
grp = {'PRE', 'POST'};
P    = U.readSheet(DataFile, 'Posture');
numP = U.getCol(P, 'Numero');
K    = U.readSheet(DataFile, 'Cinematique');
stCol = {'Inclinaison_thoracique_Pre_Calibration3', 'Protraction_scapulaire_Pre', ...
         'Rotation_mediale_scapulaire_Pre', 'Bascule_anterieure_scapulaire_Pre'};
stLabel = {'Thoracic inclination', 'Protraction', 'Medial rotation', 'Anterior tilt'};
X = cell2mat(cellfun(@(c) U.getCol(P, c), stCol(:), 'UniformOutput', false));   % 4 x n
SHRFinMin = 87;   % même seuil que PlotArticleFigures (Fig8)

rows = cell(0, 14);
% ---- H1 : décomposition de l'amplitude HG
for td = D.task
    col = @(name, g) U.alignCol(K, sprintf('%s_ROM_%s%s', td.key, name, D.grpSuffix{g}), numP);
    for g = 1:2
        Z = [col('Humerothoracique', g); col('Thoracique', g); col('ThoraciqueLateral', g)]';
        r = fitDiag(col('Humerogravitaire', g)', Z);
        nom = {'HT amplitude', 'Thoracic flexion and extension', 'Thoracic lateral tilt'};
        for k = 1:3
            rows(end + 1, :) = {'H1', td.label, grp{g}, nom{k}, r.n, r.b(k), r.p(k), r.pHC3(k), ...
                NaN, NaN, r.skew, r.pJB, r.pBP, r.cookMax}; %#ok<AGROW>
        end
    end
end
% ---- H2 et H3 : posture PRE x HG et x ln(SHR), échantillon commun par colonne
colTask = [1 2 1 2]; colGrp = [1 1 2 2];
for h = 2:3
    first = size(rows, 1) + 1;
    for c = 1:4
        td = D.task(colTask(c)); g = colGrp(c);
        if h == 2
            y = U.alignCol(K, sprintf('%s_ROM_Humerogravitaire%s', td.key, D.grpSuffix{g}), numP);
            v = ~isnan(y) & all(~isnan(X), 1);
        else
            shr = U.alignCol(K, sprintf('%s_SHR_montee%s', td.key, D.grpSuffix{g}), numP);
            fin = U.alignCol(K, sprintf('%s_SHR_fin%s', td.key, D.grpSuffix{g}), numP);
            v = fin >= SHRFinMin & shr > 0 & all(~isnan(X), 1);
            y = log(shr);
        end
        for k = 1:4
            r = fitDiag(y(v)', X(k, v)');
            rows(end + 1, :) = {sprintf('H%d', h), td.label, grp{g}, stLabel{k}, r.n, r.b, r.p, r.pHC3, ...
                NaN, NaN, r.skew, r.pJB, r.pBP, r.cookMax}; %#ok<AGROW>
        end
    end
    fam = first:size(rows, 1);
    q  = U.holm(cell2mat(rows(fam, 7)));  qh = U.holm(cell2mat(rows(fam, 8)));
    rows(fam, 9) = num2cell(q); rows(fam, 10) = num2cell(qh);
end
Check = cell2table(rows, 'VariableNames', {'Hypothesis', 'Task', 'Group', 'Predictor', 'n', 'B', ...
    'p', 'p_HC3', 'p_Holm', 'p_Holm_HC3', 'Residual_skewness', 'p_JarqueBera', 'p_BreuschPagan', 'Cook_max'});
fprintf('\nVérification des régressions (p classique vs HC3, Holm sur 16 pour H2 et H3) :\n');
disp(Check);
sig = ismember(Check.Hypothesis, {'H2', 'H3'});
change = sig & ((Check.p_Holm < 0.05) ~= (Check.p_Holm_HC3 < 0.05));
fprintf('Conclusions de Holm modifiées par HC3 : %d sur %d associations\n', nnz(change), nnz(sig));
end

% =========================================================================
% Régression y ~ 1 + Z (lignes avec NaN exclues, comme olsFit), p classique
% et HC3, diagnostics des résidus
function r = fitDiag(y, Z)
y = y(:); v = ~isnan(y) & all(~isnan(Z), 2);
y = y(v); A = [ones(numel(y), 1), Z(v, :)];
n = numel(y); k = size(A, 2); df = n - k;
AtAi = inv(A' * A); %#ok<MINV>
B = AtAi * A' * y; e = y - A * B;
h = sum((A * AtAi) .* A, 2);                         % leviers
s2 = e' * e / df;
seO = sqrt(diag(s2 * AtAi));
V3  = AtAi * (A' * (A .* (e.^2 ./ (1 - h).^2))) * AtAi;   % HC3
seH = sqrt(diag(V3));
r.n = n; r.b = B(2:end)';
r.p    = arrayfun(@(i) PostureUtils.tPval(B(i) / seO(i), df), 2:k);
r.pHC3 = arrayfun(@(i) PostureUtils.tPval(B(i) / seH(i), df), 2:k);
% Résidus : asymétrie, Jarque-Bera (chi2 à 2 ddl), Breusch-Pagan de Koenker
% (n R² de e² sur Z, chi2 à k - 1 ddl), distance de Cook
m2 = mean((e - mean(e)).^2); m3 = mean((e - mean(e)).^3); m4 = mean((e - mean(e)).^4);
r.skew = m3 / m2^1.5;
JB = n / 6 * (r.skew^2 + (m4 / m2^2 - 3)^2 / 4);
r.pJB = exp(-JB / 2);
u = e.^2; G = A \ u; R2u = 1 - sum((u - A * G).^2) / sum((u - mean(u)).^2);
r.pBP = chi2sf(n * R2u, k - 1);
r.cookMax = max(e.^2 / (k * s2) .* h ./ (1 - h).^2);
end

% Fonction de survie du chi2 à 1 ou 3 ddl (formes fermées, sans toolbox)
function p = chi2sf(x, df)
switch df
    case 1, p = erfc(sqrt(x / 2));
    case 3, p = erfc(sqrt(x / 2)) + sqrt(2 * x / pi) * exp(-x / 2);
    otherwise, error('CheckRegressionAssumptions:ddl', 'ddl %d non prévu', df);
end
end
