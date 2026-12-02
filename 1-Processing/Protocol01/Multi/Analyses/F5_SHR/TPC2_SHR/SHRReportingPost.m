% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   December 2026
% -------------------------------------------------------------------------
% Description:   SHR en POST, scaption (ANALYTIC2), pour l'abstract ISB :
%                comparaison des familles de la scoping review (A GH:ST,
%                B TH:ST, C TH:GH at peak, D contribution without a ratio)
%                selon les trois formats de reporting (overall mean ratio,
%                discrete ratio, continuous contribution). A remplacé la
%                comparaison PRE / POST préliminaire (TestSHRFormulas,
%                supprimée le 02.12.2026).
%
%                Données : SHR_Curves.xlsx du registre (dossier de données du
%                projet TPC2_SHR, patients déjà triés), courbes orientées du
%                cycle retenu (feuilles <TÂCHE>_<ART>_Clinique_oriente,
%                convention de Multi/Valeurs/Orientation.m : le mouvement
%                monte), 101 points.
%
%                Conventions : montée du bras, du
%                repos au pic HT ; repos = moyenne des BestCycle.NStart (3)
%                premiers points ; pic = moyenne de BestCycle.Win (10) points
%                autour du maximum de HT, aux mêmes points pour HT, GH, ST ;
%                session exclue si HT monte de moins de MinElevation (15 deg)
%                ; ratio vide si |dénominateur| < MinDelta (1 deg) ; à un
%                angle, GH et ST lus quand HT franchit l'angle sur la montée
%                (SHRFormulas.atAngle, règle stricte), HT = l'angle.
%
%                Familles, sur un segment de la montée (variations Δ entre
%                son début et sa fin) :
%                  A    GH:ST = ΔGH / ΔST ;
%                  B    TH:ST = ΔHT / ΔST ;
%                  C    TH:GH at peak = HT / GH à la fin du segment (angles,
%                       pas des variations) ;
%                  D_ST contribution ST = 100 x ΔST / ΔHT (%) ;
%                  D_GH contribution GH = 100 x ΔGH / ΔHT (%) ;
%                  D_SUM = D_ST + D_GH (feuille Resume seulement : 100 % si
%                       HT était la somme de GH et ST, ce que les angles
%                       d'Euler ne garantissent pas).
%                D est la famille « contribution without a ratio » : même
%                information que A et B (D_ST = 100 / B, D_GH = 100 A / B,
%                patient par patient) sur une échelle bornée, mais la
%                moyenne d'un ratio n'est pas l'inverse de la moyenne des
%                contributions.
%
%                Formats (segments) :
%                  Overall mean ratio : repos -> pic (rest–individual max) ;
%                    en option, repos -> OverallEnd (ex. 90 deg ; égal à la
%                    courbe continue lue à cet angle), désactivé par défaut ;
%                  Discrete ratio : chaque tranche de HT (Brackets : 30–60,
%                    60–90, 90–120, 120–150) ; pour C, HT / GH à la borne
%                    haute ;
%                  Continuous contribution : repos -> chaque degré de HT
%                    (ContGrid), courbe cumulée.
%                Résumé : n, moyenne, IC 95 % (t de Student), médiane, Q1, Q3.
%                Tests entre formats (formatTests) : à 60, 90, 120 et 150 deg,
%                ANOVA à mesures répétées (overall, discrete, continuous ;
%                Greenhouse-Geisser) par famille, Holm sur les tests omnibus,
%                post-hoc t appariés (Holm sur 3) ; Friedman et Wilcoxon en
%                contrôle non paramétrique ; C : t apparié (2 conditions) ;
%                normalité des résidus et des différences (Shapiro-Wilk).
% -------------------------------------------------------------------------
% Inputs  : DataFolder (char) dossier de SHR_Curves.xlsx (données du
%           registre, rien n'y est écrit depuis MAIN_TPC2)
%           Opts (struct, optionnel) : InputFile ('SHR_Curves.xlsx'),
%           OutputFile ('SHR_Reporting_POST.xlsx'), OutputFolder (dossier
%           de l'Excel, DataFolder par défaut, Abstract/Tables depuis
%           MAIN_TPC2), FigureFolder (DataFolder par défaut), Task
%           ('ANALYTIC2'), Condition ('POST'), MinElevation (15), MinDelta
%           (1), Brackets ([30 60 90 120 150]), ContGrid (30:1:170),
%           OverallEnd ([] : non calculé ; ex. 90), MinN (10, n minimal
%           tracé), Plot (true), Center ('median' : figures en médiane
%           [Q1, Q3], cohérent avec les tests non paramétriques ; 'mean' :
%           moyenne [IC 95 %])
% Outputs : R (struct) : Sessions (table, une ligne par patient : repos,
%           pic, exclusion, valeurs overall et discrete), Continuous
%           (struct, une matrice patients x ContGrid par famille), Summary
%           (table), Table (tableau de l'abstract)
%           Excel : feuilles Tableau_abstract, Resume, Overall_Discrete,
%           Tests_ANOVA, Tests_posthoc, Tests_normalite,
%           Continuous_<famille> ; figures SHR_Reporting_POST (grille
%           familles x formats) et SHR_Reporting_POST_abstract (une colonne
%           ISB, 86 mm) (.png, .pdf)
% -------------------------------------------------------------------------
% Dependencies : BestCycle, SHRFormulas
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function R = SHRReportingPost(DataFolder, Opts)

if nargin < 2, Opts = struct(); end
def = struct('InputFile', 'SHR_Curves.xlsx', 'OutputFile', 'SHR_Reporting_POST.xlsx', ...
    'FigureFolder', DataFolder, 'OutputFolder', DataFolder, 'Task', 'ANALYTIC2', 'Condition', 'POST', ...
    'MinElevation', 15, 'MinDelta', 1, 'Brackets', [30 60 90 120 150], 'ContGrid', 30:1:170, 'MinN', 10, ...
    'Plot', true, 'OverallEnd', [], 'Center', 'median');
fn = fieldnames(def);
for k = 1:numel(fn)
    if ~isfield(Opts, fn{k}), Opts.(fn{k}) = def.(fn{k}); end
    if isempty(Opts.(fn{k})) && ~strcmp(fn{k}, 'OverallEnd'), Opts.(fn{k}) = def.(fn{k}); end
end
inFile  = fullfile(DataFolder, Opts.InputFile);
outFile = fullfile(Opts.OutputFolder, Opts.OutputFile);
nPts = 101;
K  = familyKeys();            % A, B, C, D_ST, D_GH, D_SUM
nK = numel(K);

% -------------------------------------------------------------------------
% LECTURE (courbes orientées de la condition)
% -------------------------------------------------------------------------
[num, side, HT] = readCondition(inFile, [Opts.Task, '_HT_Clinique_oriente'], Opts.Condition, nPts);
[n2, ~, GH]     = readCondition(inFile, [Opts.Task, '_GH_Clinique_oriente'], Opts.Condition, nPts);
[n3, ~, ST]     = readCondition(inFile, [Opts.Task, '_ST_Clinique_oriente'], Opts.Condition, nPts);
if ~isequal(num, n2, n3), error('SHRReportingPost:rows', 'Numéros différents entre les feuilles HT, GH, ST'); end

% -------------------------------------------------------------------------
% CALCUL PAR PATIENT
% -------------------------------------------------------------------------
nS = numel(num); be = Opts.Brackets; nB = numel(be) - 1; grid = Opts.ContGrid; nG = numel(grid);
oe = Opts.OverallEnd; md = Opts.MinDelta;
rest = NaN(nS, 3); peak = NaN(nS, 3); excl = repmat({''}, nS, 1);
OV = NaN(nS, nK); OV2 = NaN(nS, nK); DIS = NaN(nS, nB, nK); CONT = NaN(nS, nG, nK);
for k = 1:nS
    ht = HT(k, :); gh = GH(k, :); st = ST(k, :);
    if any(isnan([ht, gh, st])), excl{k} = 'courbe incomplète'; continue; end
    [~, ip] = max(ht);
    w  = BestCycle.window(ip, nPts);
    r0 = 1:min(BestCycle.NStart, nPts);
    rest(k, :) = [mean(ht(r0)), mean(gh(r0)), mean(st(r0))];
    peak(k, :) = [mean(ht(w)),  mean(gh(w)),  mean(st(w))];
    if peak(k, 1) - rest(k, 1) < Opts.MinElevation
        excl{k} = sprintf('élévation HT < %g deg', Opts.MinElevation); continue;
    end
    h0 = rest(k, 1); g0 = rest(k, 2); s0 = rest(k, 3);
    % GH et ST là où HT franchit chaque angle utilisé (montée, règle stricte)
    ang = unique([be, grid, oe]);
    G = arrayfun(@(a) SHRFormulas.atAngle(ht, gh, a, ip), ang);
    S = arrayfun(@(a) SHRFormulas.atAngle(ht, st, a, ip), ang);
    at = @(a) find(ang == a, 1);
    % Overall : repos -> pic, et repos -> OverallEnd
    OV(k, :)  = segment(peak(k, 1) - h0, peak(k, 2) - g0, peak(k, 3) - s0, peak(k, 1), peak(k, 2), md);
    if ~isempty(oe)
        ie = at(oe);
        OV2(k, :) = segment(oe - h0, G(ie) - g0, S(ie) - s0, oe, G(ie), md);
    end
    % Discrete : chaque tranche
    for b = 1:nB
        i0 = at(be(b)); i1 = at(be(b + 1));
        DIS(k, b, :) = segment(be(b + 1) - be(b), G(i1) - G(i0), S(i1) - S(i0), be(b + 1), G(i1), md);
    end
    % Continuous : repos -> chaque degré
    for j = 1:nG
        ia = at(grid(j));
        if isnan(S(ia)) || isnan(G(ia)), continue; end
        CONT(k, j, :) = segment(grid(j) - h0, G(ia) - g0, S(ia) - s0, grid(j), G(ia), md);
    end
end

bl = arrayfun(@(b) sprintf('%d_%d', be(b), be(b + 1)), 1:nB, 'UniformOutput', false);
Sessions = table(num, side, rest(:, 1), peak(:, 1), rest(:, 2), peak(:, 2), rest(:, 3), peak(:, 3), excl, ...
    'VariableNames', {'Numero', 'Side', 'HT_rest', 'HT_peak', 'GH_rest', 'GH_peak', 'ST_rest', 'ST_peak', 'Exclu'});
for iK = 1:nK, Sessions.([K{iK}, '_overall']) = OV(:, iK); end
if ~isempty(oe)
    for iK = 1:nK, Sessions.(sprintf('%s_overall_rest%d', K{iK}, oe)) = OV2(:, iK); end
end
for b = 1:nB
    for iK = 1:nK
        Sessions.(discreteColumn(K{iK}, be, b)) = DIS(:, b, iK);
    end
end
Cont = struct();
for iK = 1:nK, Cont.(K{iK}) = CONT(:, :, iK); end
fprintf('%s %s : %d patients, %d exclus (%s)\n', Opts.Task, Opts.Condition, nS, sum(~cellfun(@isempty, excl)), ...
    strjoin(unique(excl(~cellfun(@isempty, excl)))', ', '));

% -------------------------------------------------------------------------
% RESUME
% -------------------------------------------------------------------------
sr = cell(0, 11);
for iK = 1:nK
    f = K{iK};
    sr(end + 1, :) = [{'Overall mean ratio', f, 'rest–individual max', NaN}, stats(OV(:, iK))]; %#ok<AGROW>
    if ~isempty(oe)
        sr(end + 1, :) = [{'Overall mean ratio', f, sprintf('rest–%d°', oe), oe}, stats(OV2(:, iK))]; %#ok<AGROW>
    end
    for b = 1:nB
        sr(end + 1, :) = [{'Discrete ratio', f, discreteLabel(f, be, b), be(b + 1)}, stats(DIS(:, b, iK))]; %#ok<AGROW>
    end
    for j = 1:nG
        sr(end + 1, :) = [{'Continuous contribution', f, sprintf('rest–%d°', grid(j)), grid(j)}, stats(CONT(:, j, iK))]; %#ok<AGROW>
    end
end
Summary = cell2table(sr, 'VariableNames', {'Format', 'Family', 'Level', 'HT_deg', 'n', 'Mean', ...
    'CI95_low', 'CI95_high', 'Median', 'Q1', 'Q3'});

% Tableau de l'abstract (A, B, C, D_ST, D_GH) : overall, discrete, et
% continuous lu aux bornes des tranches (60, 90, 120, 150 deg)
keep = ~strcmp(Summary.Family, 'D_SUM') & (strcmp(Summary.Format, 'Overall mean ratio') | ...
    strcmp(Summary.Format, 'Discrete ratio') | ...
    (strcmp(Summary.Format, 'Continuous contribution') & ismember(Summary.HT_deg, be(2:end))));
T = Summary(keep, :);
Table = table(cellfun(@familyName, T.Family, 'UniformOutput', false), T.Format, T.Level, ...
    arrayfun(@(i) fmtCI(T(i, :)), (1:height(T))', 'UniformOutput', false), ...
    arrayfun(@(i) fmtIQR(T(i, :)), (1:height(T))', 'UniformOutput', false), ...
    'VariableNames', {'Famille', 'Format', 'Niveau', 'Moyenne_IC95_n', 'Mediane_Q1_Q3'});
disp(Table);

% -------------------------------------------------------------------------
% EXPORT
% -------------------------------------------------------------------------
if ~isfolder(Opts.OutputFolder), mkdir(Opts.OutputFolder); end
if isfile(outFile), delete(outFile); end
writetable(Table, outFile, 'Sheet', 'Tableau_abstract');
writetable(Summary, outFile, 'Sheet', 'Resume');
writetable(Sessions, outFile, 'Sheet', 'Overall_Discrete');
[Anova, PostHoc, Normality] = formatTests(OV, DIS, CONT, K, be, grid);
writetable(Anova, outFile, 'Sheet', 'Tests_ANOVA');
writetable(PostHoc, outFile, 'Sheet', 'Tests_posthoc');
writetable(Normality, outFile, 'Sheet', 'Tests_normalite');
for iK = 1:nK
    if strcmp(K{iK}, 'D_SUM'), continue; end
    C = array2table(CONT(:, :, iK), 'VariableNames', arrayfun(@(a) sprintf('HT_%03d', a), grid, 'UniformOutput', false));
    writetable([table(num, 'VariableNames', {'Numero'}), C], outFile, 'Sheet', ['Continuous_', K{iK}]);
end
fprintf('Excel exporté : %s\n', outFile);

R = struct('Sessions', Sessions, 'Continuous', Cont, 'Summary', Summary, 'Table', Table, 'Grid', grid, ...
    'Anova', Anova, 'PostHoc', PostHoc, 'Normality', Normality);
if Opts.Plot
    if ~isfolder(Opts.FigureFolder), mkdir(Opts.FigureFolder); end
    plotGrid(R, Opts, fullfile(Opts.FigureFolder, 'SHR_Reporting_POST'));
    plotAbstract(R, Opts, fullfile(Opts.FigureFolder, 'SHR_Reporting_POST_abstract'));
end
end

% =========================================================================
% FAMILLES
% =========================================================================
function K = familyKeys()
K = {'A', 'B', 'C', 'D_ST', 'D_GH', 'D_SUM'};
end

% Valeurs des familles (ordre de familyKeys) sur un segment de la montée :
% dHT, dGH, dST = variations entre début et fin ; htEnd, ghEnd = angles à la
% fin (pour C) ; NaN propagés (segment non disponible)
function v = segment(dHT, dGH, dST, htEnd, ghEnd, md)
A = SHRFormulas.ratio(dGH, dST, md);
B = SHRFormulas.ratio(dHT, dST, md);
C = SHRFormulas.ratio(htEnd, ghEnd, md);
dst = 100 * SHRFormulas.ratio(dST, dHT, md);
dgh = 100 * SHRFormulas.ratio(dGH, dHT, md);
v = [A, B, C, dst, dgh, dst + dgh];
end

function s = familyName(f)
switch f
    case 'A',     s = 'A GH:ST';
    case 'B',     s = 'B TH:ST';
    case 'C',     s = 'C TH:GH at peak';
    case 'D_ST',  s = 'D ST contribution (%)';
    case 'D_GH',  s = 'D GH contribution (%)';
    case 'D_SUM', s = 'D GH + ST (%)';
end
end

% Couleur (Okabe-Ito) et repère du rythme 2:1 d'Inman dans chaque famille
function [col, ref] = familyStyle(f)
switch f
    case 'A',    col = [0.00 0.45 0.70]; ref = 2;        % bleu
    case 'B',    col = [0.84 0.37 0.00]; ref = 3;        % vermillon
    case 'C',    col = [0.00 0.62 0.45]; ref = 1.5;      % vert
    case 'D_ST', col = [0.80 0.47 0.65]; ref = 100 / 3;  % pourpre
    case 'D_GH', col = [0.34 0.71 0.91]; ref = 200 / 3;  % bleu ciel
    otherwise,   col = [0.4 0.4 0.4];    ref = NaN;
end
end

function c = discreteColumn(f, be, b)
if strcmp(f, 'C'), c = sprintf('C_discrete_at_%d', be(b + 1));
else, c = sprintf('%s_discrete_%d_%d', f, be(b), be(b + 1)); end
end

function l = discreteLabel(f, be, b)
if strcmp(f, 'C'), l = sprintf('%d°', be(b + 1));
else, l = sprintf('%d–%d°', be(b), be(b + 1)); end
end

% Données d'une famille pour les figures
function s = series(R, Opts, f)
S = R.Sessions; be = Opts.Brackets; nB = numel(be) - 1;
[s.col, s.ref] = familyStyle(f);
s.key = f; s.name = familyName(f);
s.ov  = S.([f, '_overall']);
s.ov2 = [];
if ~isempty(Opts.OverallEnd), s.ov2 = S.(sprintf('%s_overall_rest%d', f, Opts.OverallEnd)); end
s.short = strrep(f, 'D_', '');
s.dis = cell2mat(arrayfun(@(b) S.(discreteColumn(f, be, b)), 1:nB, 'UniformOutput', false));
s.dLbl = arrayfun(@(b) discreteLabel(f, be, b), 1:nB, 'UniformOutput', false);
s.cm = R.Summary(strcmp(R.Summary.Format, 'Continuous contribution') & strcmp(R.Summary.Family, f) & ...
    R.Summary.n >= Opts.MinN, :);
s.cmB = band(s.cm, Opts);     % [centre, bas, haut] de la courbe continue
end

% Centre et intervalle tracés (Opts.Center) : 'median' -> médiane [Q1, Q3]
% (tests non paramétriques), 'mean' -> moyenne [IC 95 %] ; T = lignes de
% Summary (une ligne par niveau) ou cellule de stats()
function b = band(T, Opts)
med = strcmp(Opts.Center, 'median');
if iscell(T)
    if med, b = [T{5}, T{6}, T{7}]; else, b = [T{2}, T{3}, T{4}]; end
elseif med
    b = [T.Median, T.Q1, T.Q3];
else
    b = [T.Mean, T.CI95_low, T.CI95_high];
end
end

% Texte de l'intervalle (titres et légendes des figures)
function [cName, iName] = bandNames(Opts)
if strcmp(Opts.Center, 'median'), cName = 'médiane'; iName = 'Q1–Q3';
else, cName = 'moyenne'; iName = 'IC 95 %'; end
end

% Limites communes d'un ensemble de familles : percentiles 2-98 % des
% points, bandes continues et repères inclus, 0 inclus
function lim = commonLim(ser)
allv = []; lo = 0; hi = -Inf;
for i = 1:numel(ser)
    allv = [allv; ser(i).ov(:); ser(i).ov2(:); ser(i).dis(:)]; %#ok<AGROW>
    lo = min([lo; ser(i).cmB(:, 2)]); hi = max([hi; ser(i).cmB(:, 3); ser(i).ref]);
end
allv = allv(~isnan(allv));
q = quantile7(allv, [0.02 0.98]);
lim = [min(q(1), lo), max(q(2), hi)];
lim = lim + [-1 1] * 0.04 * diff(lim);
end

% =========================================================================
% FIGURES
% =========================================================================
% Un format (c = 1 overall, 2 discrete, 3 continuous) pour un ensemble de
% familles dans un axe ; une seule famille : valeurs des moyennes écrites
function drawFormat(ax, c, ser, lim, Opts)
ink = [0.25 0.25 0.25]; nSer = numel(ser); one = nSer == 1;
hold(ax, 'on');
for i = 1:nSer
    yline(ax, ser(i).ref, ':', 'Color', ser(i).col, 'LineWidth', 1, 'HandleVisibility', 'off');
end
yline(ax, 0, '-', 'Color', [0.88 0.88 0.88], 'HandleVisibility', 'off');
switch c
    case 1   % overall : rest–individual max, et en option rest–OverallEnd
        if isempty(Opts.OverallEnd)
            % rest–individual max seul : une position par famille
            for i = 1:nSer, pointsMeanCI(ax, i, ser(i).ov, lim, ser(i).col, ink, 0.4, one, Opts); end
            set(ax, 'XTick', 1:nSer, 'XTickLabel', {ser.short}); xlim(ax, [0.4, nSer + 0.8]);
            xlabel(ax, 'rest–individual max');
        else
            % deux positions par famille (max, OverallEnd)
            for i = 1:nSer
                if one, x = [1 2]; w = 0.4; else, x = i + [-0.2 0.2]; w = 0.3; end
                pointsMeanCI(ax, x(1), ser(i).ov,  lim, ser(i).col, ink, w, one, Opts);
                pointsMeanCI(ax, x(2), ser(i).ov2, lim, ser(i).col, ink, w, one, Opts);
            end
        end
        if isempty(Opts.OverallEnd)
            % axe déjà réglé
        elseif one
            set(ax, 'XTick', [1 2], 'XTickLabel', {'rest–individual max', sprintf('rest–%d°', Opts.OverallEnd)});
            xlim(ax, [0.4 2.8]);
        else
            set(ax, 'XTick', reshape((1:nSer) + [-0.2; 0.2], 1, []), ...
                'XTickLabel', repmat({'max', sprintf('%d°', Opts.OverallEnd)}, 1, nSer));
            xlim(ax, [0.5 nSer + 0.5]);
            xlabel(ax, sprintf('rest–max  /  rest–%d°, par famille', Opts.OverallEnd));
        end
    case 2   % discrete
        nB = size(ser(1).dis, 2);
        if one, off = 0; w = 0.4; else, off = linspace(-0.27, 0.27, nSer); w = 0.5 / nSer; end
        for b = 1:nB
            for i = 1:nSer, pointsMeanCI(ax, b + off(i), ser(i).dis(:, b), lim, ser(i).col, ink, w, one, Opts); end
        end
        set(ax, 'XTick', 1:nB, 'XTickLabel', ser(1).dLbl); xlim(ax, [0.5 nB + 0.5]);
        if ~one && any(strcmp({ser.key}, 'C')), xlabel(ax, 'Tranche de HT (C : HT / GH à la borne haute)'); end
    case 3   % continuous
        for i = 1:nSer
            m = ser(i).cm; if isempty(m), continue; end
            B = ser(i).cmB;
            fill(ax, [m.HT_deg; flipud(m.HT_deg)], [B(:, 2); flipud(B(:, 3))], ser(i).col, ...
                'FaceAlpha', 0.18, 'EdgeColor', 'none', 'HandleVisibility', 'off');
            plot(ax, m.HT_deg, B(:, 1), '-', 'Color', ser(i).col, 'LineWidth', 2, 'HandleVisibility', 'off');
        end
        xlim(ax, [Opts.ContGrid(1) - 5, Opts.ContGrid(end) + 5]); set(ax, 'XTick', 30:30:180);
end
ylim(ax, lim);
set(ax, 'TickDir', 'out', 'XColor', ink, 'YColor', ink, 'FontSize', 9, 'Box', 'off', 'YGrid', 'on', ...
    'GridColor', [0.9 0.9 0.9], 'GridAlpha', 1, 'TickLabelInterpreter', 'none');
end

% Légende des familles (carré de couleur) + repère d'Inman
function lg = familyLegend(ax, ser)
ink = [0.4 0.4 0.4];
h = gobjects(1, numel(ser) + 1);
for i = 1:numel(ser)
    h(i) = plot(ax, NaN, NaN, 's', 'MarkerFaceColor', ser(i).col, 'MarkerEdgeColor', 'none', 'MarkerSize', 8);
end
h(end) = plot(ax, NaN, NaN, ':', 'Color', ink, 'LineWidth', 1);
refs = arrayfun(@(s) sprintf('%.3g', s.ref), ser, 'UniformOutput', false);
lg = legend(ax, h, [{ser.name}, {sprintf('2:1 d''Inman (%s)', strjoin(refs, ' ; '))}], ...
    'Orientation', 'horizontal', 'Box', 'off', 'FontSize', 9);
end

% Grille familles x formats : lignes A, B, C, D (contributions ST et GH),
% colonnes overall, discrete, continuous ; axe vertical commun à une ligne
function plotGrid(R, Opts, outBase)
rows = {{'A'}, {'B'}, {'C'}, {'D_ST', 'D_GH'}};
rLbl = {'A  GH:ST', 'B  TH:ST', 'C  TH:GH at peak', 'D  contribution (%)'};
ink = [0.25 0.25 0.25];
fig = figure('Color', 'w', 'Position', [50 50 1500 1300], 'Name', 'SHR POST - familles et formats');
if exist('theme', 'file'), theme(fig, 'light'); end
rng(1);
tl = tiledlayout(fig, numel(rows), 3, 'TileSpacing', 'compact', 'Padding', 'compact');
tt = {'Overall mean ratio', 'Discrete ratio', 'Continuous contribution'};
for r = 1:numel(rows)
    ser = cellfun(@(f) series(R, Opts, f), rows{r}, 'UniformOutput', false); ser = [ser{:}];
    lim = commonLim(ser);
    for c = 1:3
        ax = nexttile(tl);
        drawFormat(ax, c, ser, lim, Opts);
        if c == 1, ylabel(ax, rLbl{r}, 'FontWeight', 'bold', 'FontSize', 10); end
        if r == 1, title(ax, tt{c}, 'FontWeight', 'bold', 'FontSize', 11, 'Color', ink); end
        if r == numel(rows) && c == 3, xlabel(ax, 'HT (°), du repos à l''angle'); end
        if numel(ser) > 1 && c == 3
            lg = familyLegend(ax, ser); lg.Location = 'southeast'; lg.Orientation = 'vertical';
        end
    end
end
[cName, iName] = bandNames(Opts);
title(tl, {sprintf('SHR en scaption, %s : familles et formats de reporting', Opts.Condition), ...
    sprintf('Points : patients ; trait épais : %s ; barre / bande : %s ; pointillé : 2:1 d''Inman dans la famille', ...
    cName, iName)}, 'FontSize', 11, 'Color', ink);
exportgraphics(fig, [outBase, '.png'], 'Resolution', 300);
exportgraphics(fig, [outBase, '.pdf'], 'ContentType', 'vector');
fprintf('Figure exportée : %s (.png, .pdf)\n', outBase);
end

% Figure de l'abstract ISB 2027 (une colonne de 86 mm, Times New Roman,
% textes en anglais, légende de la figure dans le Word) : ligne 1 = ratios
% (A GH:ST, B TH:ST, C TH:GH), ligne 2 = contributions (D, ST et GH en %) ;
% colonnes = formats (overall, discrete, continuous) ; médiane et Q1–Q3
% (Opts.Center 'median', défaut ; 'mean' : moyenne et IC 95 %) seulement
% (points individuels illisibles à cette taille) ; discrete placé
% au centre de chaque tranche de HT (C : à la borne haute) ; familles
% nommées en couleur sous la colonne overall (légende commune) ;
% pointillés = rythme 2:1 d'Inman dans la famille
function plotAbstract(R, Opts, outBase)
rows = {{'A', 'B', 'C'}, {'D_ST', 'D_GH'}};
yl   = {'Ratio', 'Contribution (%)'};
lbl  = struct('A', 'GH:ST', 'B', 'TH:ST', 'C', 'TH:GH', 'D_ST', 'ST', 'D_GH', 'GH');
ink  = [0.2 0.2 0.2]; fnt = 'Times New Roman'; fs = 7;
be = Opts.Brackets; nB = numel(be) - 1;
fig = figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 8.6 8.2], 'Name', 'SHR POST - abstract');
if exist('theme', 'file'), theme(fig, 'light'); end
set(fig, 'DefaultAxesFontName', fnt, 'DefaultTextFontName', fnt, 'DefaultAxesFontSize', fs, 'DefaultTextFontSize', fs);
tl = tiledlayout(fig, 2, 3, 'TileSpacing', 'compact', 'Padding', 'tight');
tt = {{'Overall', 'mean ratio'}, {'Discrete', 'ratio'}, {'Continuous', 'contribution'}};
for r = 1:2
    keys = rows{r}; n = numel(keys);
    ser = cellfun(@(f) series(R, Opts, f), keys, 'UniformOutput', false); ser = [ser{:}];
    % Données résumées ([centre, bas, haut] selon Opts.Center) de chaque format
    ovB = cell(1, n); dS = cell(1, n); dB = cell(1, n);
    for i = 1:n
        ovB{i} = band(stats(ser(i).ov), Opts);
        dS{i}  = R.Summary(strcmp(R.Summary.Format, 'Discrete ratio') & strcmp(R.Summary.Family, keys{i}) & ...
            R.Summary.n >= Opts.MinN, :);
        dB{i}  = band(dS{i}, Opts);
    end
    % Axe vertical commun à la ligne : intervalles de tous les formats et repères
    v = [cellfun(@(b) b(2), ovB), cellfun(@(b) b(3), ovB), [ser.ref]];
    for i = 1:n, v = [v, dB{i}(:, 2)', dB{i}(:, 3)', ser(i).cmB(:, 2)', ser(i).cmB(:, 3)']; end %#ok<AGROW>
    lim = [min(v), max(v)]; lim = lim + [-1 1] * 0.06 * diff(lim);
    aBand = 0.2; if strcmp(Opts.Center, 'median'), aBand = 0.12; end   % Q1–Q3 larges : bandes plus claires
    for c = 1:3
        ax = nexttile(tl); hold(ax, 'on');
        for i = 1:n, yline(ax, ser(i).ref, ':', 'Color', ser(i).col, 'LineWidth', 0.6); end
        switch c
            case 1
                for i = 1:n
                    b = ovB{i};
                    errorbar(ax, i, b(1), b(1) - b(2), b(3) - b(1), 'o', 'Color', ser(i).col, ...
                        'MarkerFaceColor', ser(i).col, 'MarkerSize', 3.5, 'LineWidth', 0.9, 'CapSize', 3);
                end
                % noms des familles en couleur : légende commune aux trois colonnes
                tick = arrayfun(@(i) sprintf('\\color[rgb]{%.3f,%.3f,%.3f}%s', ser(i).col, lbl.(keys{i})), 1:n, ...
                    'UniformOutput', false);
                set(ax, 'XTick', 1:n, 'XTickLabel', tick, 'TickLabelInterpreter', 'tex', 'XTickLabelRotation', 0);
                xlim(ax, [0.5, n + 0.5]);
                % trois noms à peine moins larges que l'axe : 1 pt de moins
                if n == 3, ax.XAxis.FontSize = fs - 1; end
                if r == 2, xlabel(ax, 'Rest to individual max'); end
            case 2
                for i = 1:n
                    D = dS{i}; if isempty(D), continue; end
                    b = dB{i};
                    if strcmp(keys{i}, 'C'), x = D.HT_deg; else, x = D.HT_deg - (be(2) - be(1)) / 2; end
                    x = x + (i - (n + 1) / 2) * 3;   % léger décalage entre familles
                    errorbar(ax, x, b(:, 1), b(:, 1) - b(:, 2), b(:, 3) - b(:, 1), '-o', 'Color', ser(i).col, ...
                        'MarkerFaceColor', ser(i).col, 'MarkerSize', 3, 'LineWidth', 0.9, 'CapSize', 2);
                end
                xlim(ax, [be(1), be(end)] + [-5 5]); set(ax, 'XTick', [30 90 150], 'XTickLabelRotation', 0);
                if r == 2, xlabel(ax, 'HT (°), 30° brackets'); end
            case 3
                for i = 1:n
                    m = ser(i).cm; if isempty(m), continue; end
                    B = ser(i).cmB;
                    fill(ax, [m.HT_deg; flipud(m.HT_deg)], [B(:, 2); flipud(B(:, 3))], ser(i).col, ...
                        'FaceAlpha', aBand, 'EdgeColor', 'none');
                    plot(ax, m.HT_deg, B(:, 1), '-', 'Color', ser(i).col, 'LineWidth', 1.1);
                end
                xlim(ax, [Opts.ContGrid(1) - 5, Opts.ContGrid(end) + 5]); set(ax, 'XTick', [30 90 150], 'XTickLabelRotation', 0);
                if r == 2, xlabel(ax, 'HT (°), from rest'); end
        end
        ylim(ax, lim);
        set(ax, 'TickDir', 'out', 'TickLength', [0.02 0.02], 'XColor', ink, 'YColor', ink, 'Box', 'off', ...
            'YGrid', 'on', 'GridColor', [0.9 0.9 0.9], 'GridAlpha', 1, 'LineWidth', 0.5);
        if c == 1, ylabel(ax, yl{r}); end
        if r == 1, title(ax, tt{c}, 'FontSize', fs + 1, 'FontWeight', 'bold', 'Color', ink); end
    end
end
exportgraphics(fig, [outBase, '.png'], 'Resolution', 600);
exportgraphics(fig, [outBase, '.pdf'], 'ContentType', 'vector');
fprintf('Figure exportée : %s (.png, .pdf)\n', outBase);
end

% Points individuels (bornés à lim, triangle au bord sinon), centre et
% intervalle (Opts.Center : médiane [Q1, Q3] ou moyenne [IC 95 %]) ; w =
% largeur du nuage de points, label = valeur du centre écrite
function pointsMeanCI(ax, x0, v, lim, col, ink, w, label, Opts)
v = v(~isnan(v)); if isempty(v), return; end
x = x0 + (rand(size(v)) - 0.5) * w;
in = v >= lim(1) & v <= lim(2);
scatter(ax, x(in), v(in), 10, col, 'filled', 'MarkerFaceAlpha', 0.3, 'MarkerEdgeColor', 'none', 'HandleVisibility', 'off');
hi = v > lim(2); lo = v < lim(1);
if any(hi), scatter(ax, x(hi), repmat(lim(2), sum(hi), 1), 14, col, '^', 'filled', 'HandleVisibility', 'off');
    if label, text(ax, x0 + 0.6 * w, lim(2), sprintf('%d>', sum(hi)), 'FontSize', 7, 'Color', ink); end, end
if any(lo), scatter(ax, x(lo), repmat(lim(1), sum(lo), 1), 14, col, 'v', 'filled', 'HandleVisibility', 'off');
    if label, text(ax, x0 + 0.6 * w, lim(1), sprintf('%d<', sum(lo)), 'FontSize', 7, 'Color', ink); end, end
b = band(stats(v), Opts);
plot(ax, x0 + [-1 1] * 0.6 * w, [b(1) b(1)], '-', 'Color', col, 'LineWidth', 3, 'HandleVisibility', 'off');
plot(ax, [x0 x0], b(2:3), '-', 'Color', [0.1 0.1 0.1], 'LineWidth', 1.5, 'HandleVisibility', 'off');
if label
    if abs(b(1)) >= 10, fmt = '%.1f'; else, fmt = '%.2f'; end
    text(ax, x0 + 0.65 * w, b(1), sprintf(fmt, b(1)), 'FontSize', 8, 'Color', ink, 'VerticalAlignment', 'middle');
end
end

% =========================================================================
% TESTS ENTRE FORMATS
% =========================================================================
% À chaque borne haute de tranche (60, 90, 120, 150 deg), pour A, B, D_ST,
% D_GH : les trois formats sur les mêmes patients (ceux qui ont les trois
% valeurs) : overall (repos -> pic, même valeur à tous les angles),
% discrete (tranche qui finit à l'angle), continuous (repos -> angle).
%   Omnibus : ANOVA à mesures répétées à un facteur (format), correction
%     de Greenhouse-Geisser ; contrôle non paramétrique : Friedman (avec
%     correction des ex aequo) ; Holm sur l'ensemble des tests omnibus.
%   Post-hoc : t-tests appariés (overall–discrete, overall–continuous,
%     discrete–continuous), différence moyenne [IC 95 %], Holm sur les 3
%     comparaisons de l'angle ; contrôle : Wilcoxon apparié, Holm idem ;
%     calculés pour toutes les cellules, à lire si l'omnibus est
%     significatif (colonne Omnibus_signif).
%   C : discrete = continuous par construction (HT / GH à l'angle) : deux
%     conditions, t-test apparié (overall – valeur à l'angle) à la place de
%     l'ANOVA (équivalent) et Wilcoxon, dans la même famille de Holm.
%   Normalité (Shapiro-Wilk, algorithme de Royston) : résidus de l'ANOVA
%     (A, B, D) et différences de chaque paire (post-hoc, et C), avec
%     asymétrie et aplatissement en excès ; justifie le choix des tests
%     non paramétriques pour les ratios, pas de choix automatique du test.
function [Anova, PostHoc, Normality] = formatTests(OV, DIS, CONT, K, be, grid)
ser = {'A', 'B', 'D_ST', 'D_GH', 'C'}; ang = be(2:end);
fl  = {'overall', 'discrete', 'continuous'};
pairs = [1 2; 1 3; 2 3];
an = cell(0, 15); ph = cell(0, 15); nr = cell(0, 8);
for s = 1:numel(ser)
    iK = find(strcmp(K, ser{s}), 1);
    for a = 1:numel(ang)
        b = find(be(2:end) == ang(a), 1); j = find(grid == ang(a), 1);
        Y = [OV(:, iK), DIS(:, b, iK), CONT(:, j, iK)];
        if strcmp(ser{s}, 'C'), Y = Y(:, 1:2); end
        Y = Y(all(~isnan(Y), 2), :); n = size(Y, 1);
        % Normalité : résidus (3 conditions ; à 2 conditions ils valent
        % ±d/2, symétriques par construction) puis différences des paires
        if size(Y, 2) == 3
            res = Y - mean(Y, 2) - mean(Y, 1) + mean(Y(:));
            nr(end + 1, :) = [{ser{s}, ang(a), n, 'ANOVA residuals'}, normality(res(:))]; %#ok<AGROW>
            pn = pairs;
        else
            pn = [1 2];
        end
        for q = 1:size(pn, 1)
            c2 = fl{pn(q, 2)}; if size(Y, 2) == 2, c2 = 'discrete = continuous'; end
            nr(end + 1, :) = [{ser{s}, ang(a), n, sprintf('%s – %s', fl{pn(q, 1)}, c2)}, ...
                normality(Y(:, pn(q, 1)) - Y(:, pn(q, 2)))]; %#ok<AGROW>
        end
        if size(Y, 2) == 3
            A = rmAnova(Y); [Q, pQ] = friedman(Y);
            an(end + 1, :) = {ser{s}, ang(a), n, 'ANOVA MR (Greenhouse-Geisser)', A.F, A.df1, A.df2, A.eps, ...
                A.pGG, NaN, A.eta2p, 'Friedman', Q, pQ, NaN}; %#ok<AGROW>
            pr = pairs;
        else
            [t, df, pt] = pairedT(Y(:, 1) - Y(:, 2)); pw = wilcoxonSigned(Y(:, 1) - Y(:, 2));
            an(end + 1, :) = {ser{s}, ang(a), n, 't apparié (2 conditions)', t, df, NaN, NaN, ...
                pt, NaN, NaN, 'Wilcoxon apparié', NaN, pw, NaN}; %#ok<AGROW>
            pr = [1 2];
        end
        % Post-hoc
        pt3 = NaN(size(pr, 1), 1); pw3 = pt3; rows = cell(size(pr, 1), 15);
        for q = 1:size(pr, 1)
            d = Y(:, pr(q, 1)) - Y(:, pr(q, 2));
            [t, df, pt3(q)] = pairedT(d); pw3(q) = wilcoxonSigned(d);
            ci = mean(d) + [-1 1] * tq975(numel(d) - 1) * std(d) / sqrt(numel(d));
            c2 = fl{pr(q, 2)}; if size(Y, 2) == 2, c2 = 'discrete = continuous'; end
            rows(q, :) = {ser{s}, ang(a), sprintf('%s – %s', fl{pr(q, 1)}, c2), n, mean(d), ci(1), ci(2), ...
                t, df, pt3(q), NaN, pw3(q), NaN, false, NaN};
        end
        h1 = holm(pt3); h2 = holm(pw3);
        for q = 1:size(pr, 1), rows{q, 11} = h1(q); rows{q, 13} = h2(q); end
        ph = [ph; rows]; %#ok<AGROW>
    end
end
Anova = cell2table(an, 'VariableNames', {'Family', 'HT_deg', 'n', 'Test', 'Statistic', 'df1', 'df2', ...
    'epsilon_GG', 'p', 'p_Holm', 'eta2_partial', 'NP_test', 'NP_statistic', 'NP_p', 'NP_p_Holm'});
Anova.p_Holm = holm(Anova.p); Anova.NP_p_Holm = holm(Anova.NP_p);
PostHoc = cell2table(ph, 'VariableNames', {'Family', 'HT_deg', 'Comparison', 'n', 'Mean_diff', 'CI95_low', ...
    'CI95_high', 't', 'df', 'p', 'p_Holm', 'p_Wilcoxon', 'p_Wilcoxon_Holm', 'Omnibus_signif', 'Unused'});
PostHoc.Unused = [];
for i = 1:height(PostHoc)
    k = strcmp(Anova.Family, PostHoc.Family{i}) & Anova.HT_deg == PostHoc.HT_deg(i);
    PostHoc.Omnibus_signif(i) = Anova.p_Holm(k) < 0.05;
end
Normality = cell2table(nr, 'VariableNames', {'Family', 'HT_deg', 'n', 'Variable', 'W', 'p', ...
    'Skewness', 'Excess_kurtosis'});
fprintf('\nTests entre formats (ANOVA MR GG, Holm sur %d tests omnibus) :\n', height(Anova));
for i = 1:height(Anova)
    fprintf('  %-5s %3d°  n %3d  stat %7.2f  p %.3g  p Holm %.3g | %s p Holm %.3g\n', Anova.Family{i}, ...
        Anova.HT_deg(i), Anova.n(i), Anova.Statistic(i), Anova.p(i), Anova.p_Holm(i), Anova.NP_test{i}, Anova.NP_p_Holm(i));
end
end

% ANOVA à mesures répétées à un facteur (colonnes = conditions), F, ddl,
% epsilon de Greenhouse-Geisser (matrice de covariance doublement centrée),
% p corrigée, eta² partiel
function A = rmAnova(Y)
[n, k] = size(Y); gm = mean(Y(:));
SSc = n * sum((mean(Y, 1) - gm) .^ 2);
SSs = k * sum((mean(Y, 2) - gm) .^ 2);
SSe = sum((Y(:) - gm) .^ 2) - SSc - SSs;
A.df1 = k - 1; A.df2 = (k - 1) * (n - 1);
A.F = (SSc / A.df1) / (SSe / A.df2);
C = eye(k) - 1 / k; Sc = C * cov(Y) * C;
A.eps = min(1, trace(Sc) ^ 2 / ((k - 1) * sum(Sc(:) .^ 2)));
A.pGG = fUpper(A.F, A.df1 * A.eps, A.df2 * A.eps);
A.eta2p = SSc / (SSc + SSe);
end

% Friedman (colonnes = conditions), correction des ex aequo, p du chi²
function [Q, p] = friedman(Y)
[n, k] = size(Y); Rk = zeros(n, k); T = 0;
for i = 1:n
    Rk(i, :) = avgRank(Y(i, :))';
    [~, ~, g] = unique(Y(i, :)); t = accumarray(g(:), 1); T = T + sum(t .^ 3 - t);
end
Q = (12 / (n * k * (k + 1)) * sum(sum(Rk, 1) .^ 2) - 3 * n * (k + 1)) / (1 - T / (n * k * (k ^ 2 - 1)));
p = gammainc(Q / 2, (k - 1) / 2, 'upper');
end

% t-test apparié bilatéral sur les différences d
function [t, df, p] = pairedT(d)
d = d(~isnan(d)); df = numel(d) - 1;
t = mean(d) / (std(d) / sqrt(numel(d)));
p = betainc(df / (df + t ^ 2), df / 2, 0.5);
end

% {W, p, asymétrie, aplatissement en excès} d'un échantillon (biais non
% corrigé, comme scipy.stats.skew / kurtosis par défaut)
function v = normality(x)
x = x(~isnan(x)); x = x(:); m = x - mean(x);
m2 = mean(m .^ 2);
[W, p] = shapiroWilk(x);
v = {W, p, mean(m .^ 3) / m2 ^ 1.5, mean(m .^ 4) / m2 ^ 2 - 3};
end

% Shapiro-Wilk (Royston 1992 / 1995, algorithme AS R94, comme
% scipy.stats.shapiro et R shapiro.test), 4 <= n <= 5000, sans Statistics
% Toolbox ; p = queue droite de log(1 - W) normalisé
function [W, p] = shapiroWilk(x)
x = sort(x(:)); n = numel(x); W = NaN; p = NaN;
if n < 4 || n > 5000 || x(end) - x(1) < eps, return; end
pl = @(c, z) polyval(fliplr(c), z);                 % c(1) + c(2) z + ...
nn2 = floor(n / 2);
m = -sqrt(2) * erfcinv(2 * ((1:nn2)' - 0.375) / (n + 0.25));   % quantiles normaux (< 0)
summ2 = 2 * sum(m .^ 2); ssumm2 = sqrt(summ2); rsn = 1 / sqrt(n);
a = m;
a1 = pl([0, 0.221157, -0.147981, -2.071190, 4.434685, -2.706056], rsn) - m(1) / ssumm2;
if n > 5
    a2 = pl([0, 0.042981, -0.293762, -1.752461, 5.682633, -3.582633], rsn) - m(2) / ssumm2;
    fac = sqrt((summ2 - 2 * m(1) ^ 2 - 2 * m(2) ^ 2) / (1 - 2 * a1 ^ 2 - 2 * a2 ^ 2));
    a(3:end) = -m(3:end) / fac; a(2) = a2;
else
    fac = sqrt((summ2 - 2 * m(1) ^ 2) / (1 - 2 * a1 ^ 2));
    a(2:end) = -m(2:end) / fac;
end
a(1) = a1;                                          % a > 0, somme des carrés = 1/2
W = min(1, sum(a .* (x(end:-1:end - nn2 + 1) - x(1:nn2))) ^ 2 / sum((x - mean(x)) .^ 2));
w1 = log(1 - W);
if n <= 11
    gam = pl([-2.273, 0.459], n);
    if w1 >= gam, p = 1e-99; return; end
    y = -log(gam - w1);
    mu = pl([0.544, -0.39978, 0.025054, -6.714e-4], n);
    sg = exp(pl([1.3822, -0.77857, 0.062767, -0.0020322], n));
else
    y = w1;
    mu = pl([-1.5861, -0.31082, -0.083751, 0.0038915], log(n));
    sg = exp(pl([-0.4803, -0.082676, 0.0030302], log(n)));
end
p = 0.5 * erfc((y - mu) / sg / sqrt(2));
end

% Queue droite de la loi F (ddl réels possibles), sans Statistics Toolbox
function p = fUpper(F, d1, d2)
p = betainc(d2 / (d2 + d1 * F), d2 / 2, d1 / 2);
end

% Wilcoxon signé bilatéral (zéros retirés) : exact si n <= 50 sans ex
% aequo, sinon approximation normale avec correction des ex aequo, sans
% correction de continuité (comme scipy.stats.wilcoxon par défaut)
function p = wilcoxonSigned(d)
p = NaN;
d = d(d ~= 0 & ~isnan(d)); n = numel(d);
if n < 2, return; end
r  = avgRank(abs(d));
W  = sum(r(d > 0));
mu = n * (n + 1) / 4;
[~, ~, g] = unique(abs(d)); t = accumarray(g, 1);
sd = sqrt(n * (n + 1) * (2 * n + 1) / 24 - sum(t .^ 3 - t) / 48);
z  = (W - mu) / sd;
if n <= 50 && all(t == 1)
    N = n * (n + 1) / 2; c = zeros(1, N + 1); c(1) = 1;
    for k = 1:n, c(k + 1:end) = c(k + 1:end) + c(1:end - k); end
    P = c / 2 ^ n; w = round(W);
    p = min(1, 2 * min(sum(P(1:w + 1)), sum(P(w + 1:end))));
else
    p = erfc(abs(z) / sqrt(2));
end
end

% Rangs moyens (ex aequo : moyenne des rangs)
function r = avgRank(x)
x = x(:); [s, o] = sort(x); r = zeros(size(x)); n = numel(x); i = 1;
while i <= n
    j = i; while j < n && s(j + 1) == s(i), j = j + 1; end
    r(o(i:j)) = (i + j) / 2; i = j + 1;
end
end

% Correction de Holm (p ajustées, NaN ignorés)
function ph = holm(p)
ph = NaN(size(p)); ok = find(~isnan(p)); m = numel(ok);
if m == 0, return; end
[ps, o] = sort(p(ok)); adj = min(1, (m - (1:m)' + 1) .* ps(:));
adj = cummax(adj);
ph(ok(o)) = adj;
end

% =========================================================================
% OUTILS
% =========================================================================
% {n, moyenne, IC bas, IC haut, médiane, Q1, Q3}
function s = stats(x)
x = x(~isnan(x)); n = numel(x);
if n == 0, s = {0, NaN, NaN, NaN, NaN, NaN, NaN}; return; end
m = mean(x); ci = [NaN NaN];
if n > 1, ci = m + [-1 1] * tq975(n - 1) * std(x) / sqrt(n); end
q = quantile7(x, [0.25 0.5 0.75]);
s = {n, m, ci(1), ci(2), q(2), q(1), q(3)};
end

% Valeurs du tableau : 2 décimales pour les ratios, 1 pour les % (D)
function s = fmtCI(r)
if r.n == 0, s = '—'; return; end
d = decimals(r.Family{1});
s = sprintf(sprintf('%%.%df [%%.%df ; %%.%df] (%%d)', d, d, d), r.Mean, r.CI95_low, r.CI95_high, r.n);
end

function s = fmtIQR(r)
if r.n == 0, s = '—'; return; end
d = decimals(r.Family{1});
s = sprintf(sprintf('%%.%df [%%.%df ; %%.%df]', d, d, d), r.Median, r.Q1, r.Q3);
end

function d = decimals(f)
if startsWith(f, 'D'), d = 1; else, d = 2; end
end

% Courbes d'une condition dans une feuille du registre : numéros, côté (R /
% L), matrice [patients x nPts] (colonnes <COND>_000 à <COND>_100)
function [num, side, M] = readCondition(file, sheet, cond, nPts)
C = readcell(file, 'Sheet', sheet);
head = cellfun(@(h) char(string(h)), C(1, :), 'UniformOutput', false);
c0 = find(strcmp(head, sprintf('%s_000', cond)), 1);
if isempty(c0) || c0 + nPts - 1 > numel(head) || ~strcmp(head{c0 + nPts - 1}, sprintf('%s_%03d', cond, nPts - 1))
    error('SHRReportingPost:format', 'Colonnes %s_000 à %s_%03d absentes de %s', cond, cond, nPts - 1, sheet);
end
isNum = cellfun(@(x) isnumeric(x) && isscalar(x) && ~isnan(x), C(:, 1)); isNum(1) = false;
num  = cell2mat(C(isNum, 1));
side = cellfun(@(c) char(string(c)), C(isNum, 3), 'UniformOutput', false);
side(strcmp(side, 'G')) = {'L'}; side(strcmp(side, 'D')) = {'R'};
vals = C(isNum, c0:c0 + nPts - 1);
ok = cellfun(@(x) isnumeric(x) && isscalar(x), vals);
M = NaN(size(vals)); M(ok) = cell2mat(vals(ok));
end

% Quantiles type 7 et quantile 0.975 de Student, sans Statistics Toolbox
function q = quantile7(x, p)
q = NaN(size(p)); x = sort(x(:)); n = numel(x);
if n == 0, return; end
for i = 1:numel(p)
    h = (n - 1) * p(i) + 1; lo = floor(h); hi = min(lo + 1, n);
    q(i) = x(lo) + (h - lo) * (x(hi) - x(lo));
end
end

function t = tq975(df)
x = betaincinv(0.05, df / 2, 0.5);
t = sqrt(df * (1 - x) / x);
end
