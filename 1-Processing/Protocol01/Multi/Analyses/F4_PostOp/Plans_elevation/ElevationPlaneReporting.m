% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   December 2026
% -------------------------------------------------------------------------
% Description:   Plans d'élévation utilisés par les patients pendant la
%                montée du bras, en élévation sagittale (ANALYTIC1) et
%                frontale (ANALYTIC2), PRE et POST, pour le projet
%                d'Antonin. Cohorte : épaules de la feuille Posture de
%                Data_posture.xlsx (article E02_01).
%
%                Données : .mat complet de chaque épaule (Joint.T découpé en
%                cycles ; cycles.mat ne garde que les angles d'Euler),
%                cycle retenu par BestCycle.select (même cycle que les
%                valeurs du registre). Les .mat ne sont lus qu'une fois :
%                axes de l'humérus gardés dans CacheFile, relu ensuite
%                (Opts.Reload = true pour relire les .mat).
%
%                Plan d'élévation, géométrique (sans séquence d'Euler) :
%                axe longitudinal de l'humérus (Y, du coude vers la tête)
%                exprimé dans le repère proximal, direction du coude d =
%                -Y ; élévation = angle entre l'humérus et la verticale du
%                repère (acos), plan = atan2(d antérieur, d latéral), 0 deg
%                = plan frontal, 90 deg = plan sagittal (flexion), > 90 deg
%                = adduction horizontale, < 0 = en arrière du plan frontal ;
%                latéral = +Z à droite, -Z à gauche (même convention des
%                deux côtés). Ramené à ]-90, 270].
%                  HT : humérus / thorax (Joint 1/6) ; identique à
%                       Joint.ElevationPlane du pipeline (vérifié sur une
%                       épaule droite et une gauche, 03.12.2026) ;
%                  HG : humérus / repère patient gravitaire (Joint 12/13) ;
%                       égal à Y1 de la séquence YXY à droite ; à gauche Y1
%                       du pipeline est décalé de 180 deg (ambiguïté de la
%                       séquence), le calcul géométrique ne l'est pas.
%                Le plan n'est pas défini bras le long du corps : il est lu
%                à partir de PlaneFrom (30 deg d'élévation).
%
%                Montée et reporting (comme SHRReportingPost) : repos =
%                moyenne des BestCycle.NStart premiers points de
%                l'élévation, pic = moyenne de BestCycle.Win points autour
%                de son maximum, montée = du début du cycle au maximum ;
%                exclu si l'élévation monte de moins de MinElevation ; à un
%                angle, plan lu quand l'élévation franchit l'angle sur la
%                montée (interpolation linéaire, NaN si le cycle part
%                au-dessus de l'angle ou ne l'atteint pas). Formats :
%                  Overall    : moyenne du plan de PlaneFrom au pic (un
%                               point par degré d'élévation), et plan au
%                               pic (moyenne de Win points) ;
%                  Discrete   : moyenne du plan dans chaque tranche
%                               d'élévation (Brackets), si la tranche est
%                               atteinte en entier ;
%                  Continuous : plan à chaque degré d'élévation (ContGrid).
%                Résumé : n, moyenne, IC 95 % (t de Student), médiane, Q1,
%                Q3 ; répartition des patients par plan (Overall et pic) :
%                < 15 deg frontal, 15 à 45 scapulaire, 45 à 75
%                intermédiaire, >= 75 sagittal.
% -------------------------------------------------------------------------
% Inputs  : DatabaseFile (char) dossier Patients\ du projet (ou ancienne
%           base, voir ShoulderFiles)
%           DataFile     (char) Data_posture.xlsx (feuille Posture)
%           Opts (struct, optionnel) : OutputFolder (requis), OutputFile
%           ('Plans_elevation.xlsx'), CacheFile ('Plans_elevation_axes.mat',
%           dans OutputFolder), Reload (false), Conditions ({'PRE','POST'}),
%           Frames ({'HT'} ; {'HT','HG'} pour ajouter la gravité), MinElevation (15), PlaneFrom (30),
%           Brackets ([30 60 90 120 150]), ContGrid (30:1:170), MinN (10, n
%           minimal tracé), Plot (true), Center ('median' : médiane [Q1,
%           Q3] ; 'mean' : moyenne [IC 95 %]), NShoulders ([] : toute la
%           cohorte ; N : N épaules tirées au hasard, graine 1, fichiers
%           suffixés _echantillonN)
% Outputs : R (struct) : Axes (données lues), Sessions (table, une ligne
%           par épaule x repère x condition x tâche), Summary (table),
%           Repartition (table), Continuous (struct)
%           Excel : feuilles Resume, Repartition, Sessions,
%           Cont_<repère>_<condition>_<tâche>
%           Figures (.png, .pdf) : Plans_elevation_<repère> (tâches x
%           formats, PRE et POST) et Plans_elevation_<repère>_courbes
%           (courbe de chaque épaule et médiane)
% -------------------------------------------------------------------------
% Dependencies : BestCycle, ShoulderFiles, ReadPostureSheet
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function R = ElevationPlaneReporting(DatabaseFile, DataFile, Opts)

if nargin < 3, Opts = struct(); end
def = struct('OutputFolder', '', 'OutputFile', 'Plans_elevation.xlsx', 'CacheFile', 'Plans_elevation_axes.mat', ...
    'Reload', false, 'Conditions', {{'PRE', 'POST'}}, 'Frames', {{'HT'}}, 'MinElevation', 15, ...
    'PlaneFrom', 30, 'Brackets', [30 60 90 120 150], 'ContGrid', 30:1:170, 'MinN', 10, 'Plot', true, ...
    'Center', 'median', 'NShoulders', []);
fn = fieldnames(def);
for k = 1:numel(fn)
    if ~isfield(Opts, fn{k}) || isempty(Opts.(fn{k})), Opts.(fn{k}) = def.(fn{k}); end
end
if isempty(Opts.OutputFolder), error('ElevationPlaneReporting:output', 'Opts.OutputFolder manquant'); end
if ~isfolder(Opts.OutputFolder), mkdir(Opts.OutputFolder); end
Opts.Tasks = {'ANALYTIC1', 'ANALYTIC2'};
% Échantillon : fichiers suffixés (cache, Excel, figures) pour ne pas les
% confondre avec ceux de la cohorte entière
Opts.Tag = '';
if ~isempty(Opts.NShoulders), Opts.Tag = sprintf('_echantillon%d', Opts.NShoulders); end
[~, b, e] = fileparts(Opts.CacheFile);  Opts.CacheFile  = [b, Opts.Tag, e];
[~, b, e] = fileparts(Opts.OutputFile); Opts.OutputFile = [b, Opts.Tag, e];

% -------------------------------------------------------------------------
% LECTURE (axe de l'humérus du cycle retenu, ou cache)
% -------------------------------------------------------------------------
cache = fullfile(Opts.OutputFolder, Opts.CacheFile);
if ~Opts.Reload && isfile(cache)
    L = load(cache, 'Axes'); Axes = L.Axes;
    fprintf('Axes relus dans %s (Opts.Reload = true pour relire les .mat)\n', cache);
else
    Axes = readAxes(DatabaseFile, DataFile, Opts);
    save(cache, 'Axes');
    fprintf('Axes gardés dans %s\n', cache);
end

% -------------------------------------------------------------------------
% CALCUL PAR ÉPAULE
% -------------------------------------------------------------------------
be = Opts.Brackets; nB = numel(be) - 1; grid = Opts.ContGrid; nG = numel(grid);
bl = arrayfun(@(b) sprintf('%d_%d', be(b), be(b + 1)), 1:nB, 'UniformOutput', false);
sess = cell(0, 12 + nB); Cont = struct(); sr = cell(0, 13); rp = cell(0, 10);
for f = 1:numel(Opts.Frames)
    for c = 1:numel(Opts.Conditions)
        for t = 1:numel(Opts.Tasks)
            fr = Opts.Frames{f}; cd = Opts.Conditions{c}; tk = Opts.Tasks{t};
            D = Axes.(fr).(cd).(tk);
            nS = numel(Axes.Numero);
            OV = NaN(nS, 1); PK = NaN(nS, 1); DIS = NaN(nS, nB); CONT = NaN(nS, nG);
            for s = 1:nS
                el = D.Elev(s, :); pl = D.Plane(s, :);
                excl = '';
                if all(isnan(el))
                    excl = 'pas de cycle';
                else
                    [~, ip] = max(el);
                    w = BestCycle.window(ip, numel(el));
                    r0 = mean(el(1:BestCycle.NStart)); pe = mean(el(w));
                    if pe - r0 < Opts.MinElevation
                        excl = sprintf('élévation < %g deg', Opts.MinElevation);
                    else
                        CONT(s, :) = arrayfun(@(a) atAngle(el, pl, a, ip), grid);
                        PK(s) = mean(pl(w));
                        ov = CONT(s, grid >= Opts.PlaneFrom);
                        if any(~isnan(ov)), OV(s) = mean(ov, 'omitnan'); end
                        for b = 1:nB
                            j = grid >= be(b) & grid <= be(b + 1);
                            if ~isnan(CONT(s, find(grid == be(b + 1), 1)))
                                DIS(s, b) = mean(CONT(s, j), 'omitnan');
                            end
                        end
                    end
                end
                if isempty(excl), cy = D.Cycle(s); else, cy = NaN; end
                if strcmp(excl, 'pas de cycle'), r0 = NaN; pe = NaN; end
                sess(end + 1, :) = [{Axes.Numero(s), Axes.Side{s}, fr, cd, tk, cy, r0, pe, PK(s), OV(s)}, ...
                    num2cell(DIS(s, :)), {excl, ''}]; %#ok<AGROW>
            end
            Cont.(fr).(cd).(tk) = CONT;
            % Résumé
            base = {fr, cd, tk};
            sr(end + 1, :) = [base, {'Overall', sprintf('moyenne de %d deg au pic', Opts.PlaneFrom), NaN}, stats(OV)]; %#ok<AGROW>
            sr(end + 1, :) = [base, {'Overall', 'au pic', NaN}, stats(PK)]; %#ok<AGROW>
            for b = 1:nB
                sr(end + 1, :) = [base, {'Discrete', sprintf('%d à %d deg', be(b), be(b + 1)), (be(b) + be(b + 1)) / 2}, stats(DIS(:, b))]; %#ok<AGROW>
            end
            for j = 1:nG
                sr(end + 1, :) = [base, {'Continuous', sprintf('%d deg', grid(j)), grid(j)}, stats(CONT(:, j))]; %#ok<AGROW>
            end
            rp(end + 1, :) = [base, {sprintf('moyenne de %d deg au pic', Opts.PlaneFrom)}, bands(OV)]; %#ok<AGROW>
            rp(end + 1, :) = [base, {'au pic'}, bands(PK)]; %#ok<AGROW>
        end
    end
end
Sessions = cell2table(sess, 'VariableNames', [{'Numero', 'Side', 'Repere', 'Condition', 'Tache', 'Cycle', ...
    'Elevation_repos', 'Elevation_pic', 'Plan_pic', sprintf('Plan_moyen_%d_pic', Opts.PlaneFrom)}, ...
    strcat('Plan_', bl), {'Exclu', 'Unused'}]);
Sessions.Unused = [];
Summary = cell2table(sr, 'VariableNames', {'Repere', 'Condition', 'Tache', 'Format', 'Niveau', 'Elevation_deg', ...
    'n', 'Moyenne', 'IC95_bas', 'IC95_haut', 'Mediane', 'Q1', 'Q3'});
Repartition = cell2table(rp, 'VariableNames', {'Repere', 'Condition', 'Tache', 'Mesure', 'n', ...
    'Pct_frontal_moins15', 'Pct_scapulaire_15_45', 'Pct_intermediaire_45_75', 'Pct_sagittal_75_plus', 'Pct_hors_0_90'});

% Console : plan moyen de la montée et répartition
fprintf('\nPlan d''élévation pendant la montée (médiane [Q1 ; Q3], deg ; 0 = frontal, 90 = sagittal)\n');
for i = 1:height(Summary)
    if ~strcmp(Summary.Format{i}, 'Overall'), continue; end
    fprintf('  %-2s %-4s %-9s %-24s n %3d  %6.1f [%6.1f ; %6.1f]\n', Summary.Repere{i}, Summary.Condition{i}, ...
        Summary.Tache{i}, Summary.Niveau{i}, Summary.n(i), Summary.Mediane(i), Summary.Q1(i), Summary.Q3(i));
end
disp(Repartition);
nEx = sum(~cellfun(@isempty, Sessions.Exclu));
fprintf('%d épaules lues, %d lignes exclues (%s)\n', numel(Axes.Numero), nEx, ...
    strjoin(unique(Sessions.Exclu(~cellfun(@isempty, Sessions.Exclu)))', ', '));

% -------------------------------------------------------------------------
% EXPORT
% -------------------------------------------------------------------------
outFile = fullfile(Opts.OutputFolder, Opts.OutputFile);
if isfile(outFile), delete(outFile); end
writetable(Summary, outFile, 'Sheet', 'Resume');
writetable(Repartition, outFile, 'Sheet', 'Repartition');
writetable(Sessions, outFile, 'Sheet', 'Sessions');
for f = 1:numel(Opts.Frames)
    for c = 1:numel(Opts.Conditions)
        for t = 1:numel(Opts.Tasks)
            fr = Opts.Frames{f}; cd = Opts.Conditions{c}; tk = Opts.Tasks{t};
            C = array2table(Cont.(fr).(cd).(tk), 'VariableNames', arrayfun(@(a) sprintf('Elev_%03d', a), grid, 'UniformOutput', false));
            writetable([table(Axes.Numero, Axes.Side, 'VariableNames', {'Numero', 'Side'}), C], outFile, ...
                'Sheet', sprintf('Cont_%s_%s_%s', fr, cd, tk));
        end
    end
end
fprintf('Excel exporté : %s\n', outFile);

R = struct('Axes', Axes, 'Sessions', Sessions, 'Summary', Summary, 'Repartition', Repartition, ...
    'Continuous', Cont, 'Grid', grid);
if Opts.Plot
    for f = 1:numel(Opts.Frames)
        plotFormats(R, Opts, Opts.Frames{f}, fullfile(Opts.OutputFolder, ['Plans_elevation_', Opts.Frames{f}, Opts.Tag]));
        plotCurves(R, Opts, Opts.Frames{f}, fullfile(Opts.OutputFolder, ['Plans_elevation_', Opts.Frames{f}, '_courbes', Opts.Tag]));
        plotPolar(R, Opts, Opts.Frames{f}, fullfile(Opts.OutputFolder, ['Plans_elevation_', Opts.Frames{f}, '_polaire', Opts.Tag]));
    end
end
end

% =========================================================================
% LECTURE DES .MAT
% =========================================================================
% Axes.<HT|HG>.<COND>.<TÂCHE>.Elev / .Plane [épaules x 101] (cycle retenu),
% .Cycle [épaules x 1] ; Axes.Numero, Axes.Side
function Axes = readAxes(DatabaseFile, DataFile, Opts)
P = ReadPostureSheet(DataFile, 'Posture');
nums = P.Numero(~isnan(P.Numero));
fileList = ShoulderFiles(DatabaseFile, 'complet');
if isempty(fileList), error('ElevationPlaneReporting:noDatabase', 'Aucun .mat dans %s', DatabaseFile); end
% Dossiers <n°>_<ID>_<côté> : seules les épaules de la cohorte sont lues
keep = true(size(fileList));
for i = 1:numel(fileList)
    [~, dos] = fileparts(fileparts(fileList{i}));
    n = str2double(regexp(dos, '^\d+', 'match', 'once'));
    if ~isnan(n), keep(i) = ismember(n, nums); end
end
fileList = fileList(keep);
% Échantillon aléatoire reproductible (graine 1, sans toucher au générateur global)
if ~isempty(Opts.NShoulders) && Opts.NShoulders < numel(fileList)
    rs = RandStream('mt19937ar', 'Seed', 1);
    fileList = fileList(sort(randperm(rs, numel(fileList), Opts.NShoulders)));
    fprintf('Échantillon de %d épaules (graine 1)\n', Opts.NShoulders);
end
jHT = struct('R', 1, 'L', 6); jHG = struct('R', 12, 'L', 13);

nMax = numel(nums);
Axes = struct('Numero', NaN(0, 1), 'Side', {{}});
for fr = Opts.Frames
    for cd = Opts.Conditions
        for tk = Opts.Tasks
            Axes.(fr{1}).(cd{1}).(tk{1}) = struct('Elev', NaN(nMax, 101), 'Plane', NaN(nMax, 101), 'Cycle', NaN(nMax, 1));
        end
    end
end
row = 0; t0 = tic;
for iF = 1:numel(fileList)
    fprintf('Chargement %d/%d : %s\n', iF, numel(fileList), fileList{iF});
    S = load(fileList{iF}, 'Database');
    for iP = 1:numel(S.Database)
        d = S.Database(iP);
        if isempty(d.Numero) || ~ismember(d.Numero, nums), continue; end
        sides = d.Side; if ischar(sides), sides = cellstr(sides(:)); end
        sd = sides{1}; cf = [lower(sd), 'cycle'];
        row = row + 1;
        Axes.Numero(row, 1) = d.Numero; Axes.Side{row, 1} = sd;
        for cd = Opts.Conditions
            if ~isfield(d, cd{1}) || ~isstruct(d.(cd{1})) || ~isfield(d.(cd{1}), 'Trial'), continue; end
            T = d.(cd{1}).Trial;
            for tk = Opts.Tasks
                k = find(strcmp({T.task}, tk{1}), 1);
                if isempty(k), continue; end
                Sel = BestCycle.select(T(k), tk{1}, sd);
                if isnan(Sel.idx), continue; end
                for fr = Opts.Frames
                    if strcmp(fr{1}, 'HT'), j = jHT.(sd); else, j = jHG.(sd); end
                    [el, pl] = humerusPlane(T(k), j, cf, Sel.idx, sd);
                    if isempty(el), continue; end
                    Axes.(fr{1}).(cd{1}).(tk{1}).Elev(row, :)  = el;
                    Axes.(fr{1}).(cd{1}).(tk{1}).Plane(row, :) = pl;
                    Axes.(fr{1}).(cd{1}).(tk{1}).Cycle(row)    = Sel.idx;
                end
            end
        end
    end
    clear S
end
% Lignes non remplies (épaules de la feuille sans .mat)
for fr = Opts.Frames
    for cd = Opts.Conditions
        for tk = Opts.Tasks
            D = Axes.(fr{1}).(cd{1}).(tk{1});
            Axes.(fr{1}).(cd{1}).(tk{1}) = struct('Elev', D.Elev(1:row, :), 'Plane', D.Plane(1:row, :), 'Cycle', D.Cycle(1:row));
        end
    end
end
fprintf('%d épaules lues sur %d de la feuille Posture (%.0f s)\n', row, numel(nums), toc(t0));
end

% Élévation et plan d'élévation (deg, 101 points) du cycle c de Joint j :
% axe Y de l'humérus dans le repère proximal (colonne 2 de T), coude = -Y
function [el, pl] = humerusPlane(t, j, cf, c, sd)
el = []; pl = [];
if numel(t.Joint) < j || ~isfield(t.Joint(j), 'T') || ~isstruct(t.Joint(j).T) || ~isfield(t.Joint(j).T, cf), return; end
M = t.Joint(j).T.(cf);
if isempty(M) || size(M, 4) < c, return; end
y = reshape(M(1:3, 2, :, c), 3, []);
y = y ./ vecnorm(y);                       % T interpolé terme à terme : renormalisé
lat = 1; if strcmp(sd, 'L'), lat = -1; end
el = acosd(max(-1, min(1, y(2, :))));
pl = atan2d(-y(1, :), -lat * y(3, :));
pl = mod(pl + 90, 360) - 90;               % ]-90, 270]
end

% Plan quand l'élévation franchit theta sur la montée (points 1 à ip),
% interpolation linéaire ; NaN si départ au-dessus de theta ou pas atteint
% (même règle que SHRFormulas.atAngle)
function v = atAngle(el, x, theta, ip)
v = NaN;
i = find(el(1:ip) >= theta, 1);
if isempty(i) || i == 1, return; end
f = (theta - el(i - 1)) / (el(i) - el(i - 1));
v = x(i - 1) + f * (x(i) - x(i - 1));
end

% =========================================================================
% FIGURES
% =========================================================================
% Tâches (lignes) x formats (colonnes : overall, discrete, continuous), PRE
% rouge et POST bleu ; repères 0 (frontal), 30 (plan de la scapula,
% indicatif) et 90 deg (sagittal)
function plotFormats(R, Opts, fr, outBase)
[cols, tl, ink] = style(Opts);
be = Opts.Brackets; nB = numel(be) - 1; nC = numel(Opts.Conditions);
fig = figure('Color', 'w', 'Position', [50 50 1450 850], 'Name', ['Plans d''élévation ', fr]);
if exist('theme', 'file'), theme(fig, 'light'); end
rng(1);
lay = tiledlayout(fig, 2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
tt = {'Overall', 'Discrete (tranches de 30 deg)', 'Continuous'};
lim = planeLim(R, fr);
[cName, iName] = bandNames(Opts);
for t = 1:numel(Opts.Tasks)
    tk = Opts.Tasks{t};
    for c = 1:3
        ax = nexttile(lay); hold(ax, 'on'); refs(ax);
        h = gobjects(1, nC);
        for k = 1:nC
            cd = Opts.Conditions{k};
            S = R.Sessions(strcmp(R.Sessions.Repere, fr) & strcmp(R.Sessions.Condition, cd) & strcmp(R.Sessions.Tache, tk), :);
            Q = R.Summary(strcmp(R.Summary.Repere, fr) & strcmp(R.Summary.Condition, cd) & strcmp(R.Summary.Tache, tk), :);
            off = (k - (nC + 1) / 2) * 0.3;
            switch c
                case 1
                    v = {S.(sprintf('Plan_moyen_%d_pic', Opts.PlaneFrom)), S.Plan_pic};
                    for m = 1:2, pointsBand(ax, m + off, v{m}, lim, cols(k, :), ink, 0.25, Opts); end
                    h(k) = plot(ax, NaN, NaN, 's', 'MarkerFaceColor', cols(k, :), 'MarkerEdgeColor', 'none', 'MarkerSize', 8);
                case 2
                    for b = 1:nB
                        v = S.(sprintf('Plan_%d_%d', be(b), be(b + 1)));
                        if sum(~isnan(v)) < Opts.MinN, continue; end   % tranche atteinte par trop peu d'épaules
                        pointsBand(ax, b + off, v, lim, cols(k, :), ink, 0.25, Opts);
                    end
                case 3
                    m = Q(strcmp(Q.Format, 'Continuous') & Q.n >= Opts.MinN, :);
                    if isempty(m), continue; end
                    B = band(m, Opts);
                    fill(ax, [m.Elevation_deg; flipud(m.Elevation_deg)], [B(:, 2); flipud(B(:, 3))], cols(k, :), ...
                        'FaceAlpha', 0.18, 'EdgeColor', 'none');
                    plot(ax, m.Elevation_deg, B(:, 1), '-', 'Color', cols(k, :), 'LineWidth', 2);
            end
        end
        switch c
            case 1
                set(ax, 'XTick', [1 2], 'XTickLabel', {sprintf('moyenne de %d deg au pic', Opts.PlaneFrom), 'au pic'});
                xlim(ax, [0.4 2.6]);
                if t == 1
                    legend(ax, h, Opts.Conditions, 'Location', 'northeast', 'Box', 'off', 'AutoUpdate', 'off');
                end
            case 2
                set(ax, 'XTick', 1:nB, 'XTickLabel', arrayfun(@(b) sprintf('%d à %d', be(b), be(b + 1)), 1:nB, ...
                    'UniformOutput', false));
                xlim(ax, [0.5 nB + 0.5]);
                if t == numel(Opts.Tasks), xlabel(ax, sprintf('Élévation %s (deg)', fr)); end
            case 3
                xlim(ax, [Opts.ContGrid(1) - 5, Opts.ContGrid(end) + 5]); set(ax, 'XTick', 30:30:180);
                if t == numel(Opts.Tasks), xlabel(ax, sprintf('Élévation %s (deg), montée', fr)); end
        end
        ylim(ax, lim);
        set(ax, 'TickDir', 'out', 'XColor', ink, 'YColor', ink, 'FontSize', 9, 'Box', 'off', 'YGrid', 'on', ...
            'GridColor', [0.9 0.9 0.9], 'GridAlpha', 1, 'TickLabelInterpreter', 'none');
        if c == 1, ylabel(ax, {taskName(tk), 'Plan d''élévation (deg)'}, 'FontWeight', 'bold'); end
        if t == 1, title(ax, tt{c}, 'FontWeight', 'bold', 'FontSize', 11, 'Color', ink); end
    end
end
title(lay, {sprintf('Plan d''élévation pendant la montée du bras, %s', tl.(fr)), ...
    sprintf(['Points : épaules ; trait épais : %s ; barre ou bande : %s ; ', ...
    'repères 0 deg frontal, 30 deg plan de la scapula (indicatif), 90 deg sagittal'], cName, iName)}, ...
    'FontSize', 11, 'Color', ink);
exportFigure(fig, outBase);
end

% Courbe de chaque épaule (gris) et médiane : tâches (lignes) x conditions
% (colonnes), plan en fonction de l'élévation sur la montée
function plotCurves(R, Opts, fr, outBase)
[cols, tl, ink] = style(Opts);
nC = numel(Opts.Conditions); grid = R.Grid;
fig = figure('Color', 'w', 'Position', [80 80 1100 850], 'Name', ['Plans d''élévation ', fr, ', courbes']);
if exist('theme', 'file'), theme(fig, 'light'); end
lay = tiledlayout(fig, 2, nC, 'TileSpacing', 'compact', 'Padding', 'compact');
lim = planeLim(R, fr);
for t = 1:numel(Opts.Tasks)
    for k = 1:nC
        tk = Opts.Tasks{t}; cd = Opts.Conditions{k};
        ax = nexttile(lay); hold(ax, 'on'); refs(ax);
        Y = R.Continuous.(fr).(cd).(tk);
        Y = Y(any(~isnan(Y), 2), :);
        plot(ax, grid, Y', '-', 'Color', [0.55 0.55 0.55 0.3], 'LineWidth', 0.5);
        ok = sum(~isnan(Y), 1) >= Opts.MinN;
        md = NaN(1, numel(grid));
        for j = find(ok), q = quantile7(Y(~isnan(Y(:, j)), j), 0.5); md(j) = q; end
        plot(ax, grid, md, '-', 'Color', cols(k, :), 'LineWidth', 2.4);
        xlim(ax, [grid(1) - 5, grid(end) + 5]); ylim(ax, lim); set(ax, 'XTick', 30:30:180);
        set(ax, 'TickDir', 'out', 'XColor', ink, 'YColor', ink, 'FontSize', 9, 'Box', 'off', 'YGrid', 'on', ...
            'GridColor', [0.9 0.9 0.9], 'GridAlpha', 1);
        title(ax, sprintf('%s, %s (n = %d)', taskName(tk), cd, size(Y, 1)), 'FontSize', 10, 'Color', ink);
        if k == 1, ylabel(ax, 'Plan d''élévation (deg)'); end
        if t == numel(Opts.Tasks), xlabel(ax, sprintf('Élévation %s (deg), montée', fr)); end
    end
end
title(lay, {sprintf('Plan d''élévation de chaque épaule pendant la montée, %s', tl.(fr)), ...
    'Gris : épaules ; trait épais : médiane (au moins MinN épaules) ; repères 0 deg frontal, 30 deg scapula, 90 deg sagittal'}, ...
    'FontSize', 11, 'Color', ink);
exportFigure(fig, outBase);
end

% Vue circulaire (vue de dessus) : angle = plan d'élévation (0 deg frontal,
% à droite ; 90 deg sagittal, en haut ; même lecture à droite et à gauche),
% rayon = élévation ; trajectoire de montée de chaque épaule (de PlaneFrom
% au pic, gris), plan médian à chaque degré d'élévation (couleur, au moins
% MinN épaules) et pic de chaque épaule (points) ; tâches (lignes) x
% conditions (colonnes)
function plotPolar(R, Opts, fr, outBase)
[cols, tl, ink] = style(Opts);
nC = numel(Opts.Conditions); grid = R.Grid;
rMax = 30 * ceil((max(grid) + 5) / 30);
fig = figure('Color', 'w', 'Position', [80 60 1100 1000], 'Name', ['Plans d''élévation ', fr, ', vue circulaire']);
if exist('theme', 'file'), theme(fig, 'light'); end
lay = tiledlayout(fig, numel(Opts.Tasks), nC, 'TileSpacing', 'compact', 'Padding', 'compact');
refsA = [0 30 90]; refsL = {'Frontal', 'Scapula', 'Sagittal'};
for t = 1:numel(Opts.Tasks)
    for k = 1:nC
        tk = Opts.Tasks{t}; cd = Opts.Conditions{k};
        pax = polaraxes(lay); pax.Layout.Tile = (t - 1) * nC + k; hold(pax, 'on');
        for i = 1:numel(refsA)
            polarplot(pax, deg2rad(refsA(i)) * [1 1], [0 rMax], ':', 'Color', [0.45 0.45 0.45], 'LineWidth', 1);
        end
        Y = R.Continuous.(fr).(cd).(tk);
        Y = Y(any(~isnan(Y), 2), :);
        for s = 1:size(Y, 1)
            ok = ~isnan(Y(s, :));
            polarplot(pax, deg2rad(Y(s, ok)), grid(ok), '-', 'Color', [0.55 0.55 0.55 0.25], 'LineWidth', 0.5);
        end
        S = R.Sessions(strcmp(R.Sessions.Repere, fr) & strcmp(R.Sessions.Condition, cd) & strcmp(R.Sessions.Tache, tk) & ...
            cellfun(@isempty, R.Sessions.Exclu), :);
        polarscatter(pax, deg2rad(S.Plan_pic), S.Elevation_pic, 10, cols(k, :), 'filled', 'MarkerFaceAlpha', 0.45);
        Q = R.Summary(strcmp(R.Summary.Repere, fr) & strcmp(R.Summary.Condition, cd) & strcmp(R.Summary.Tache, tk) & ...
            strcmp(R.Summary.Format, 'Continuous') & R.Summary.n >= Opts.MinN, :);
        polarplot(pax, deg2rad(Q.Mediane), Q.Elevation_deg, '-', 'Color', cols(k, :), 'LineWidth', 2.6);
        % secteur -30 à 150 deg (plans observés), noms des plans dans les graduations
        th = -30:30:150;
        thl = arrayfun(@(a) sprintf('%d°', a), th, 'UniformOutput', false);
        for i = 1:numel(refsA), thl{th == refsA(i)} = sprintf('%d° %s', refsA(i), lower(refsL{i})); end
        set(pax, 'ThetaZeroLocation', 'right', 'ThetaDir', 'counterclockwise', 'ThetaLim', [-30 150], ...
            'ThetaTick', th, 'ThetaTickLabel', thl, 'RLim', [0 rMax], 'RTick', 30:30:rMax, 'RAxisLocation', -30, ...
            'FontSize', 8, 'ThetaColor', ink, 'RColor', ink, 'GridColor', [0.8 0.8 0.8], 'GridAlpha', 1);
        title(pax, sprintf('%s, %s (n = %d)', taskName(tk), cd, size(Y, 1)), 'FontSize', 10, 'Color', ink);
    end
end
title(lay, {sprintf('Vue circulaire : plan d''élévation pendant la montée, %s', tl.(fr)), ...
    sprintf(['Angle : plan d''élévation (0 deg frontal, 90 deg sagittal) ; rayon : élévation %s (deg) ; ', ...
    'gris : chaque épaule de %d deg au pic ; trait : médiane ; points : pic'], fr, Opts.PlaneFrom)}, ...
    'FontSize', 11, 'Color', ink);
exportFigure(fig, outBase);
end

function [cols, tl, ink] = style(Opts)
cols = [0.80 0.10 0.15; 0.00 0.45 0.70];   % PRE rouge, POST bleu (comme les figures de l'article)
if numel(Opts.Conditions) == 1 && strcmp(Opts.Conditions{1}, 'POST'), cols = cols(2, :); end
tl = struct('HT', 'humérus par rapport au thorax (HT)', 'HG', 'humérus par rapport à la gravité (HG)');
ink = [0.25 0.25 0.25];
end

function s = taskName(tk)
switch tk
    case 'ANALYTIC1', s = 'Élévation sagittale';
    case 'ANALYTIC2', s = 'Élévation frontale';
    otherwise,        s = tk;
end
end

% Repères horizontaux : 0 frontal, 30 scapula (indicatif), 90 sagittal
function refs(ax)
yline(ax, 0,  '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 1, 'HandleVisibility', 'off');
yline(ax, 30, ':', 'Color', [0.5 0.5 0.5], 'LineWidth', 1, 'HandleVisibility', 'off');
yline(ax, 90, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 1, 'HandleVisibility', 'off');
end

% Axe vertical commun à un repère : percentiles 1 à 99 % des plans continus,
% 0 et 90 inclus
function lim = planeLim(R, fr)
v = [];
for cd = fieldnames(R.Continuous.(fr))'
    for tk = fieldnames(R.Continuous.(fr).(cd{1}))'
        x = R.Continuous.(fr).(cd{1}).(tk{1}); v = [v; x(~isnan(x))]; %#ok<AGROW>
    end
end
if isempty(v), lim = [-30 120]; return; end
q = quantile7(v, [0.01 0.99]);
lim = [min(q(1), -10), max(q(2), 100)];
lim = lim + [-1 1] * 0.04 * diff(lim);
end

% Points individuels (bornés à lim, triangle au bord sinon), centre et
% intervalle (Opts.Center), valeur du centre écrite
function pointsBand(ax, x0, v, lim, col, ink, w, Opts)
v = v(~isnan(v)); if isempty(v), return; end
x = x0 + (rand(size(v)) - 0.5) * w;
in = v >= lim(1) & v <= lim(2);
scatter(ax, x(in), v(in), 9, col, 'filled', 'MarkerFaceAlpha', 0.3, 'MarkerEdgeColor', 'none', 'HandleVisibility', 'off');
hi = v > lim(2); lo = v < lim(1);
if any(hi), scatter(ax, x(hi), repmat(lim(2), sum(hi), 1), 14, col, '^', 'filled', 'HandleVisibility', 'off'); end
if any(lo), scatter(ax, x(lo), repmat(lim(1), sum(lo), 1), 14, col, 'v', 'filled', 'HandleVisibility', 'off'); end
b = band(stats(v), Opts);
plot(ax, x0 + [-1 1] * 0.6 * w, [b(1) b(1)], '-', 'Color', col, 'LineWidth', 3, 'HandleVisibility', 'off');
plot(ax, [x0 x0], b(2:3), '-', 'Color', [0.1 0.1 0.1], 'LineWidth', 1.5, 'HandleVisibility', 'off');
text(ax, x0 + 0.62 * w, b(1), sprintf('%.0f', b(1)), 'FontSize', 8, 'Color', ink, 'VerticalAlignment', 'middle');
end

% [centre, bas, haut] : 'median' -> médiane [Q1, Q3], 'mean' -> moyenne
% [IC 95 %] ; T = lignes de Summary ou cellule de stats()
function b = band(T, Opts)
med = strcmp(Opts.Center, 'median');
if iscell(T)
    if med, b = [T{5}, T{6}, T{7}]; else, b = [T{2}, T{3}, T{4}]; end
elseif med
    b = [T.Mediane, T.Q1, T.Q3];
else
    b = [T.Moyenne, T.IC95_bas, T.IC95_haut];
end
end

function [cName, iName] = bandNames(Opts)
if strcmp(Opts.Center, 'median'), cName = 'médiane'; iName = 'Q1 à Q3';
else, cName = 'moyenne'; iName = 'IC 95 %'; end
end

function exportFigure(fig, outBase)
exportgraphics(fig, [outBase, '.png'], 'Resolution', 300);
exportgraphics(fig, [outBase, '.pdf'], 'ContentType', 'vector');
fprintf('Figure exportée : %s (.png, .pdf)\n', outBase);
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

% {n, % < 15, % 15 à 45, % 45 à 75, % >= 75, % hors de [0, 90]}
function s = bands(x)
x = x(~isnan(x)); n = numel(x);
if n == 0, s = {0, NaN, NaN, NaN, NaN, NaN}; return; end
p = @(k) 100 * sum(k) / n;
s = {n, p(x < 15), p(x >= 15 & x < 45), p(x >= 45 & x < 75), p(x >= 75), p(x < 0 | x > 90)};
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
