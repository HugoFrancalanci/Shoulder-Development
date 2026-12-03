% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   December 2026
% -------------------------------------------------------------------------
% Description:   Plans d'élévation utilisés par les patients pendant la
%                montée du bras, en élévation sagittale (ANALYTIC1) et
%                frontale (ANALYTIC2), PRE et POST, pour le projet MP1
%                Avatar. Cohorte : épaules de la feuille Posture
%                de Data_posture.xlsx (article E02_01).
%
%                Données : .mat complet de chaque épaule (Joint.T découpé en
%                cycles ; cycles.mat ne garde que les angles d'Euler),
%                cycle retenu par BestCycle.select (même cycle que les
%                valeurs du registre), date de la séance (fin du chemin
%                Database.<COND>.Date, aaaammjj). Les .mat ne sont lus
%                qu'une fois : axes de l'humérus et dates gardés dans
%                CacheFile, relu ensuite (Opts.Reload = true pour relire ;
%                relecture automatique si le cache n'a pas les dates).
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
%                  HT : humérus / thorax (Joint 1/6), défaut ; identique à
%                       Joint.ElevationPlane du pipeline (vérifié sur une
%                       épaule droite et une gauche, 03.12.2026) ;
%                  HG : humérus / repère patient gravitaire (Joint 12/13),
%                       Frames = {'HT', 'HG'} ; égal à Y1 de la séquence YXY
%                       à droite ; à gauche Y1 du pipeline est décalé de 180
%                       deg (ambiguïté de la séquence), le calcul
%                       géométrique ne l'est pas.
%                Le plan n'est pas défini bras le long du corps : il est lu
%                à partir de PlaneFrom (30 deg d'élévation).
%
%                Montée (comme SHRReportingPost) : repos = moyenne des
%                BestCycle.NStart premiers points de l'élévation, pic =
%                moyenne de BestCycle.Win points autour de son maximum,
%                montée = du début du cycle au maximum ; exclu si
%                l'élévation monte de moins de MinElevation ; à un angle,
%                plan lu quand l'élévation franchit l'angle sur la montée
%                (interpolation linéaire, NaN si le cycle part au-dessus de
%                l'angle ou ne l'atteint pas). Valeurs par épaule : plan à
%                chaque degré d'élévation (ContGrid), plan moyen de
%                PlaneFrom au pic (un point par degré), plan au pic (moyenne
%                de Win points), plan moyen par tranche (Brackets).
%                Respect de la consigne : écart = |plan moyen de la montée -
%                plan demandé| (Targets : 90 deg en sagittale, 0 deg en
%                frontale) ; rang par tâche et condition, et score de
%                l'épaule = moyenne de ses écarts (tâches et conditions
%                disponibles).
%                Années : année de la séance (PRE et POST chacune la leur).
%
%                Figures (PNG, vue circulaire de dessus : angle = plan
%                d'élévation, 0 deg frontal à droite, 90 deg sagittal en
%                haut ; rayon = élévation ; lignes = tâches, colonnes =
%                PRE, POST) :
%                  Plans_elevation_<repère>_polaire : trajectoire de
%                      chaque épaule (gris), médiane, pics ;
%                  Plans_elevation_<repère>_annees : médiane de chaque
%                      année (au moins MinYear épaules) ;
%                  Plans_elevation_<repère>_consignes : les NWorst épaules
%                      les plus éloignées du plan demandé, en couleur et
%                      numérotées, sur les autres en gris.
% -------------------------------------------------------------------------
% Inputs  : DatabaseFile (char) dossier Patients\ du projet (ou ancienne
%           base, voir ShoulderFiles)
%           DataFile     (char) Data_posture.xlsx (feuille Posture)
%           Opts (struct, optionnel) : OutputFolder (requis, cache),
%           FigureFolder et ExcelFolder (OutputFolder par défaut),
%           OutputFile ('Plans_elevation_cohorte.xlsx'), CacheFile
%           ('Plans_elevation_axes.mat'), Reload (false), Conditions
%           ({'PRE','POST'}), Frames ({'HT'}), MinElevation (15),
%           PlaneFrom (30), Brackets ([30 60 90 120 150]), ContGrid
%           (30:1:170), MinN (10, n minimal de la médiane tracée), Targets
%           (struct ANALYTIC1 90, ANALYTIC2 0), NWorst (10), MinYear (5),
%           Plot (true), NShoulders ([] : toute la cohorte ; N : N épaules
%           tirées au hasard, graine 1, fichiers suffixés _echantillonN)
% Outputs : R (struct) : Axes (données lues), Sessions (table, une ligne
%           par épaule x repère x condition x tâche), Summary, Repartition,
%           Respect (par épaule), Years (table), Continuous (struct)
%           Excel (ExcelFolder) : feuilles Lisez_moi, Sessions,
%           Respect_consigne, Par_annee, Resume, Repartition,
%           Cont_<repère>_<condition>_<tâche> (plan à chaque degré),
%           Brut_<repère>_<condition>_<tâche>_elev / _plan (101 points du
%           cycle retenu)
%           Figures PNG (FigureFolder) : voir plus haut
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
def = struct('OutputFolder', '', 'FigureFolder', '', 'ExcelFolder', '', 'OutputFile', 'Plans_elevation_cohorte.xlsx', ...
    'CacheFile', 'Plans_elevation_axes.mat', 'Reload', false, 'Conditions', {{'PRE', 'POST'}}, 'Frames', {{'HT'}}, ...
    'MinElevation', 15, 'PlaneFrom', 30, 'Brackets', [30 60 90 120 150], 'ContGrid', 30:1:170, 'MinN', 10, ...
    'Targets', struct('ANALYTIC1', 90, 'ANALYTIC2', 0), 'NWorst', 10, 'MinYear', 5, 'Plot', true, 'NShoulders', []);
fn = fieldnames(def);
for k = 1:numel(fn)
    if ~isfield(Opts, fn{k}) || isempty(Opts.(fn{k})), Opts.(fn{k}) = def.(fn{k}); end
end
if isempty(Opts.OutputFolder), error('ElevationPlaneReporting:output', 'Opts.OutputFolder manquant'); end
if isempty(Opts.FigureFolder), Opts.FigureFolder = Opts.OutputFolder; end
if isempty(Opts.ExcelFolder),  Opts.ExcelFolder  = Opts.OutputFolder; end
for d = {Opts.OutputFolder, Opts.FigureFolder, Opts.ExcelFolder}
    if ~isfolder(d{1}), mkdir(d{1}); end
end
Opts.Tasks = {'ANALYTIC1', 'ANALYTIC2'};
% Échantillon : fichiers suffixés (cache, Excel, figures) pour ne pas les
% confondre avec ceux de la cohorte entière
Opts.Tag = '';
if ~isempty(Opts.NShoulders), Opts.Tag = sprintf('_echantillon%d', Opts.NShoulders); end
[~, b, e] = fileparts(Opts.CacheFile);  Opts.CacheFile  = [b, Opts.Tag, e];
[~, b, e] = fileparts(Opts.OutputFile); Opts.OutputFile = [b, Opts.Tag, e];

% -------------------------------------------------------------------------
% LECTURE (axe de l'humérus du cycle retenu et date, ou cache)
% -------------------------------------------------------------------------
cache = fullfile(Opts.OutputFolder, Opts.CacheFile);
reload = Opts.Reload || ~isfile(cache);
if ~reload
    L = load(cache, 'Axes'); Axes = L.Axes;
    if ~isfield(Axes, 'Year') || any(~isfield(Axes, Opts.Frames))
        fprintf('Cache sans les dates ou sans le repère demandé : relecture des .mat\n');
        reload = true;
    else
        fprintf('Axes relus dans %s (Opts.Reload = true pour relire les .mat)\n', cache);
    end
end
if reload
    Axes = readAxes(DatabaseFile, DataFile, Opts);
    save(cache, 'Axes');
    fprintf('Axes gardés dans %s\n', cache);
end

% -------------------------------------------------------------------------
% CALCUL PAR ÉPAULE
% -------------------------------------------------------------------------
be = Opts.Brackets; nB = numel(be) - 1; grid = Opts.ContGrid; nG = numel(grid);
bl = arrayfun(@(b) sprintf('%d_%d', be(b), be(b + 1)), 1:nB, 'UniformOutput', false);
nS = numel(Axes.Numero);
sess = cell(0, 15 + nB); Cont = struct(); sr = cell(0, 13); rp = cell(0, 10);
for f = 1:numel(Opts.Frames)
    for c = 1:numel(Opts.Conditions)
        for t = 1:numel(Opts.Tasks)
            fr = Opts.Frames{f}; cd = Opts.Conditions{c}; tk = Opts.Tasks{t};
            D = Axes.(fr).(cd).(tk); tg = Opts.Targets.(tk);
            OV = NaN(nS, 1); PK = NaN(nS, 1); DIS = NaN(nS, nB); CONT = NaN(nS, nG);
            for s = 1:nS
                el = D.Elev(s, :); pl = D.Plane(s, :);
                excl = ''; r0 = NaN; pe = NaN;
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
                sess(end + 1, :) = [{Axes.Numero(s), Axes.Side{s}, fr, cd, tk, Axes.Year.(cd)(s), cy, r0, pe, ...
                    PK(s), OV(s), tg, abs(OV(s) - tg), NaN}, num2cell(DIS(s, :)), {excl}]; %#ok<AGROW>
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
ovName = sprintf('Plan_moyen_%d_pic', Opts.PlaneFrom);
Sessions = cell2table(sess, 'VariableNames', [{'Numero', 'Side', 'Repere', 'Condition', 'Tache', 'Annee', 'Cycle', ...
    'Elevation_repos', 'Elevation_pic', 'Plan_pic', ovName, 'Plan_demande', 'Ecart_consigne', 'Rang_ecart'}, ...
    strcat('Plan_', bl), {'Exclu'}]);
% Rang de l'écart dans chaque repère x condition x tâche (1 = le plus éloigné)
[g, ~] = findgroups(Sessions.Repere, Sessions.Condition, Sessions.Tache);
for k = 1:max(g)
    i = find(g == k & ~isnan(Sessions.Ecart_consigne));
    [~, o] = sort(Sessions.Ecart_consigne(i), 'descend');
    Sessions.Rang_ecart(i(o)) = (1:numel(i))';
end
Summary = cell2table(sr, 'VariableNames', {'Repere', 'Condition', 'Tache', 'Format', 'Niveau', 'Elevation_deg', ...
    'n', 'Moyenne', 'IC95_bas', 'IC95_haut', 'Mediane', 'Q1', 'Q3'});
Repartition = cell2table(rp, 'VariableNames', {'Repere', 'Condition', 'Tache', 'Mesure', 'n', ...
    'Pct_frontal_moins15', 'Pct_scapulaire_15_45', 'Pct_intermediaire_45_75', 'Pct_sagittal_75_plus', 'Pct_hors_0_90'});
Respect = respectTable(Sessions, Axes, Opts);
Years = yearTable(Sessions, ovName, Opts);

% Console
fprintf('\nPlan d''élévation pendant la montée (médiane [Q1 ; Q3], deg ; 0 = frontal, 90 = sagittal)\n');
for i = find(strcmp(Summary.Format, 'Overall'))'
    fprintf('  %-2s %-4s %-9s %-24s n %3d  %6.1f [%6.1f ; %6.1f]\n', Summary.Repere{i}, Summary.Condition{i}, ...
        Summary.Tache{i}, Summary.Niveau{i}, Summary.n(i), Summary.Mediane(i), Summary.Q1(i), Summary.Q3(i));
end
fprintf('\nÉpaules les plus éloignées de la consigne (%s, score = moyenne des écarts) :\n', Opts.Frames{1});
disp(Respect(1:min(Opts.NWorst, height(Respect)), :));
disp(Years);
nEx = sum(~cellfun(@isempty, Sessions.Exclu));
fprintf('%d épaules lues, %d lignes exclues (%s)\n', nS, nEx, ...
    strjoin(unique(Sessions.Exclu(~cellfun(@isempty, Sessions.Exclu)))', ', '));

% -------------------------------------------------------------------------
% EXPORT
% -------------------------------------------------------------------------
outFile = fullfile(Opts.ExcelFolder, Opts.OutputFile);
if isfile(outFile), delete(outFile); end
writecell(readme(Opts, ovName), outFile, 'Sheet', 'Lisez_moi');
writetable(Sessions, outFile, 'Sheet', 'Sessions');
writetable(Respect, outFile, 'Sheet', 'Respect_consigne');
writetable(Years, outFile, 'Sheet', 'Par_annee');
writetable(Summary, outFile, 'Sheet', 'Resume');
writetable(Repartition, outFile, 'Sheet', 'Repartition');
id = table(Axes.Numero, Axes.Side, 'VariableNames', {'Numero', 'Side'});
pts = arrayfun(@(a) sprintf('P%03d', a), 0:100, 'UniformOutput', false);
for f = 1:numel(Opts.Frames)
    for c = 1:numel(Opts.Conditions)
        for t = 1:numel(Opts.Tasks)
            fr = Opts.Frames{f}; cd = Opts.Conditions{c}; tk = Opts.Tasks{t};
            yr = table(Axes.Year.(cd), 'VariableNames', {'Annee'});
            C = array2table(Cont.(fr).(cd).(tk), 'VariableNames', arrayfun(@(a) sprintf('Elev_%03d', a), grid, 'UniformOutput', false));
            writetable([id, yr, C], outFile, 'Sheet', sprintf('Cont_%s_%s_%s', fr, cd, tk));
            D = Axes.(fr).(cd).(tk);
            writetable([id, yr, array2table(D.Elev, 'VariableNames', pts)], outFile, 'Sheet', sprintf('Brut_%s_%s_%s_elev', fr, cd, tk));
            writetable([id, yr, array2table(D.Plane, 'VariableNames', pts)], outFile, 'Sheet', sprintf('Brut_%s_%s_%s_plan', fr, cd, tk));
        end
    end
end
fprintf('Excel exporté : %s\n', outFile);

R = struct('Axes', Axes, 'Sessions', Sessions, 'Summary', Summary, 'Repartition', Repartition, ...
    'Respect', Respect, 'Years', Years, 'Continuous', Cont, 'Grid', grid);
if Opts.Plot
    for f = 1:numel(Opts.Frames)
        fr = Opts.Frames{f}; base = fullfile(Opts.FigureFolder, ['Plans_elevation_', fr]);
        plotPolar(R, Opts, fr, [base, '_polaire', Opts.Tag]);
        plotYears(R, Opts, fr, [base, '_annees', Opts.Tag]);
        plotWorst(R, Opts, fr, [base, '_consignes', Opts.Tag]);
    end
end
end

% =========================================================================
% TABLES
% =========================================================================
% Une ligne par épaule, triée du plus grand au plus petit score (moyenne des
% écarts à la consigne, premier repère) ; écart de chaque tâche x condition
function T = respectTable(S, Axes, Opts)
fr = Opts.Frames{1}; nS = numel(Axes.Numero);
cols = {}; E = NaN(nS, 0);
for c = 1:numel(Opts.Conditions)
    for t = 1:numel(Opts.Tasks)
        cd = Opts.Conditions{c}; tk = Opts.Tasks{t};
        k = strcmp(S.Repere, fr) & strcmp(S.Condition, cd) & strcmp(S.Tache, tk);
        [~, loc] = ismember(Axes.Numero, S.Numero(k));
        v = S.Ecart_consigne(k); e = NaN(nS, 1); e(loc > 0) = v(loc(loc > 0));
        E(:, end + 1) = e; %#ok<AGROW>
        cols{end + 1} = sprintf('Ecart_%s_%s', taskShort(tk), cd); %#ok<AGROW>
    end
end
T = [table(Axes.Numero, Axes.Side, mean(E, 2, 'omitnan'), sum(~isnan(E), 2), ...
    'VariableNames', {'Numero', 'Side', 'Score_ecart_moyen', 'n_mesures'}), array2table(E, 'VariableNames', cols)];
T = sortrows(T(T.n_mesures > 0, :), 'Score_ecart_moyen', 'descend');
T.Rang = (1:height(T))';
T = movevars(T, 'Rang', 'Before', 1);
end

% Par repère x condition x tâche x année : n, plan moyen de la montée
% (médiane, Q1, Q3), écart médian à la consigne
function Y = yearTable(S, ovName, Opts)
rows = cell(0, 9);
for f = 1:numel(Opts.Frames)
    for c = 1:numel(Opts.Conditions)
        for t = 1:numel(Opts.Tasks)
            fr = Opts.Frames{f}; cd = Opts.Conditions{c}; tk = Opts.Tasks{t};
            k = strcmp(S.Repere, fr) & strcmp(S.Condition, cd) & strcmp(S.Tache, tk) & ~isnan(S.(ovName));
            for y = unique(S.Annee(k & ~isnan(S.Annee)))'
                v = S.(ovName)(k & S.Annee == y); e = S.Ecart_consigne(k & S.Annee == y);
                q = quantile7(v, [0.25 0.5 0.75]);
                rows(end + 1, :) = {fr, cd, tk, y, numel(v), q(2), q(1), q(3), quantile7(e, 0.5)}; %#ok<AGROW>
            end
        end
    end
end
Y = cell2table(rows, 'VariableNames', {'Repere', 'Condition', 'Tache', 'Annee', 'n', 'Plan_moyen_mediane', ...
    'Plan_moyen_Q1', 'Plan_moyen_Q3', 'Ecart_consigne_mediane'});
end

function C = readme(Opts, ovName)
C = {
    'Plans d''élévation pendant la montée du bras (projet MP1 Avatar)', '';
    'Cohorte', 'Épaules de Data_posture.xlsx (feuille Posture, article E02_01), cycle retenu par BestCycle';
    'Tâches', 'ANALYTIC1 = élévation sagittale ; ANALYTIC2 = élévation frontale';
    'Repère', sprintf('%s : humérus par rapport au thorax (HT), calcul géométrique depuis Joint.T', strjoin(Opts.Frames, ', '));
    'Plan d''élévation', '0 deg = plan frontal, 90 deg = plan sagittal (vers l''avant), > 90 = adduction horizontale, < 0 = en arrière du plan frontal';
    'Élévation', 'Angle entre l''humérus et la verticale du thorax (deg)';
    'Montée', sprintf('Du début du cycle au pic d''élévation ; exclu si l''élévation monte de moins de %g deg', Opts.MinElevation);
    ovName, sprintf('Plan moyen de %d deg d''élévation au pic (un point par degré)', Opts.PlaneFrom);
    'Plan_pic', 'Plan au pic (moyenne de 10 points autour du maximum)';
    'Ecart_consigne', sprintf('|%s - Plan_demande| ; Plan_demande = %d deg (sagittale), %d deg (frontale)', ovName, ...
        Opts.Targets.ANALYTIC1, Opts.Targets.ANALYTIC2);
    'Rang_ecart', '1 = épaule la plus éloignée de la consigne dans sa tâche et sa condition';
    'Respect_consigne', 'Une ligne par épaule, score = moyenne des écarts disponibles (tâches x PRE, POST), trié du plus éloigné au plus proche';
    'Par_annee', 'Année de la séance (PRE et POST chacune la leur)';
    'Cont_*', sprintf('Plan d''élévation à chaque degré d''élévation de la montée (%d à %d deg)', Opts.ContGrid(1), Opts.ContGrid(end));
    'Brut_*', 'Élévation (_elev) et plan (_plan) du cycle retenu, 101 points, montée et descente';
    'Numero', 'Numéro de l''épaule dans la cohorte (pas de nom)'};
end

% =========================================================================
% LECTURE DES .MAT
% =========================================================================
% Axes.<HT|HG>.<COND>.<TÂCHE>.Elev / .Plane [épaules x 101] (cycle retenu),
% .Cycle [épaules x 1] ; Axes.Numero, Axes.Side, Axes.Year.<COND>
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
for cd = Opts.Conditions, Axes.Year.(cd{1}) = NaN(nMax, 1); end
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
            Axes.Year.(cd{1})(row) = sessionYear(d.(cd{1}));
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
for cd = Opts.Conditions, Axes.Year.(cd{1}) = Axes.Year.(cd{1})(1:row); end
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

% Année de la séance : fin du chemin Database.<COND>.Date (...\aaaammjj)
function y = sessionYear(c)
y = NaN;
if ~isfield(c, 'Date') || isempty(c.Date), return; end
tok = regexp(char(c.Date), '(\d{8})\D*$', 'tokens', 'once');
if ~isempty(tok), y = str2double(tok{1}(1:4)); end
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
% FIGURES (vue circulaire de dessus)
% =========================================================================
% Toutes les épaules : trajectoire de montée (gris), médiane (couleur, au
% moins MinN épaules), pic de chaque épaule (points)
function plotPolar(R, Opts, fr, outBase)
[cols, tl, ink] = style(Opts);
[fig, lay, rMax] = polarFigure(Opts, R.Grid, ['Plans d''élévation ', fr, ', vue circulaire']);
for t = 1:numel(Opts.Tasks)
    for k = 1:numel(Opts.Conditions)
        tk = Opts.Tasks{t}; cd = Opts.Conditions{k};
        pax = polarTile(lay, t, k, Opts, rMax);
        n = greyTrajectories(pax, R.Continuous.(fr).(cd).(tk), R.Grid, 0.25);
        S = rowsOf(R.Sessions, fr, cd, tk); S = S(cellfun(@isempty, S.Exclu), :);
        polarscatter(pax, deg2rad(S.Plan_pic), S.Elevation_pic, 10, cols(k, :), 'filled', 'MarkerFaceAlpha', 0.45);
        [md, el] = medianTrajectory(R.Continuous.(fr).(cd).(tk), R.Grid, Opts.MinN);
        polarplot(pax, deg2rad(md), el, '-', 'Color', cols(k, :), 'LineWidth', 2.6);
        title(pax, sprintf('%s, %s (n = %d)', taskName(tk), cd, n), 'FontSize', 10, 'Color', ink);
    end
end
title(lay, {sprintf('Plan d''élévation pendant la montée, %s', tl.(fr)), ...
    sprintf(['Angle : plan d''élévation (0 deg frontal, 90 deg sagittal) ; rayon : élévation %s (deg) ; ', ...
    'gris : chaque épaule de %d deg au pic ; trait : médiane ; points : pic'], fr, Opts.PlaneFrom)}, ...
    'FontSize', 11, 'Color', ink);
exportFigure(fig, outBase);
end

% Médiane de chaque année de séance (au moins MinYear épaules), couleur du
% plus ancien (bleu foncé) au plus récent (jaune)
function plotYears(R, Opts, fr, outBase)
[~, tl, ink] = style(Opts);
allY = unique(R.Sessions.Annee(~isnan(R.Sessions.Annee)));
cmap = parula(numel(allY) + 1); cmap = cmap(1:end - 1, :);
[fig, lay, rMax] = polarFigure(Opts, R.Grid, ['Plans d''élévation ', fr, ', par année']);
for t = 1:numel(Opts.Tasks)
    for k = 1:numel(Opts.Conditions)
        tk = Opts.Tasks{t}; cd = Opts.Conditions{k};
        pax = polarTile(lay, t, k, Opts, rMax);
        Y = R.Continuous.(fr).(cd).(tk); yr = R.Axes.Year.(cd);
        h = gobjects(0); lbl = {}; skip = {};
        for iy = 1:numel(allY)
            sel = yr == allY(iy) & any(~isnan(Y), 2);
            if ~any(sel), continue; end
            if sum(sel) < Opts.MinYear, skip{end + 1} = sprintf('%d (%d)', allY(iy), sum(sel)); continue; end %#ok<AGROW>
            [md, el] = medianTrajectory(Y(sel, :), R.Grid, max(3, ceil(Opts.MinYear / 2)));
            h(end + 1) = polarplot(pax, deg2rad(md), el, '-', 'Color', cmap(iy, :), 'LineWidth', 2); %#ok<AGROW>
            lbl{end + 1} = sprintf('%d (n = %d)', allY(iy), sum(sel)); %#ok<AGROW>
        end
        if ~isempty(h)
            lg = legend(pax, h, lbl, 'FontSize', 7, 'Box', 'off', 'Location', 'southwest');
            lg.Title.String = 'Année de la séance';
        end
        ttl = sprintf('%s, %s', taskName(tk), cd);
        if ~isempty(skip), ttl = {ttl, sprintf('non tracées (< %d épaules) : %s', Opts.MinYear, strjoin(skip, ', '))}; end
        title(pax, ttl, 'FontSize', 10, 'Color', ink);
    end
end
title(lay, {sprintf('Évolution du plan d''élévation au fil des années, %s', tl.(fr)), ...
    sprintf('Médiane des épaules de chaque année de séance, de %d deg au pic ; rayon : élévation %s (deg)', ...
    Opts.PlaneFrom, fr)}, 'FontSize', 11, 'Color', ink);
exportFigure(fig, outBase);
end

% Les NWorst épaules les plus éloignées du plan demandé (écart du plan
% moyen de la montée), en couleur et numérotées ; plan demandé en trait
% épais ; autres épaules en gris
function plotWorst(R, Opts, fr, outBase)
[cols, tl, ink] = style(Opts);
[fig, lay, rMax] = polarFigure(Opts, R.Grid, ['Plans d''élévation ', fr, ', respect de la consigne']);
for t = 1:numel(Opts.Tasks)
    for k = 1:numel(Opts.Conditions)
        tk = Opts.Tasks{t}; cd = Opts.Conditions{k}; tg = Opts.Targets.(tk);
        pax = polarTile(lay, t, k, Opts, rMax);
        Y = R.Continuous.(fr).(cd).(tk);
        n = greyTrajectories(pax, Y, R.Grid, 0.18);
        polarplot(pax, deg2rad(tg) * [1 1], [0 rMax], '-', 'Color', [0.1 0.1 0.1], 'LineWidth', 2);
        S = rowsOf(R.Sessions, fr, cd, tk);
        S = sortrows(S(~isnan(S.Ecart_consigne), :), 'Ecart_consigne', 'descend');
        S = S(1:min(Opts.NWorst, height(S)), :);
        for i = 1:height(S)
            s = find(R.Axes.Numero == S.Numero(i), 1); ok = ~isnan(Y(s, :));
            th = deg2rad(Y(s, ok)); r = R.Grid(ok);
            polarplot(pax, th, r, '-', 'Color', cols(k, :), 'LineWidth', 1.4);
            text(pax, th(end), r(end) + 6, sprintf('%d', S.Numero(i)), 'FontSize', 7, 'Color', cols(k, :), ...
                'FontWeight', 'bold', 'HorizontalAlignment', 'center');
        end
        title(pax, {sprintf('%s, %s (n = %d)', taskName(tk), cd, n), ...
            sprintf('plan demandé %d deg ; %d plus éloignées : écart %.0f à %.0f deg', tg, height(S), ...
            min(S.Ecart_consigne), max(S.Ecart_consigne))}, 'FontSize', 10, 'Color', ink);
    end
end
title(lay, {sprintf('Épaules qui respectent le moins la consigne, %s', tl.(fr)), ...
    sprintf(['Couleur et numéro : les %d épaules dont le plan moyen de la montée (de %d deg au pic) est le plus loin ', ...
    'du plan demandé (trait noir) ; gris : autres épaules'], Opts.NWorst, Opts.PlaneFrom)}, 'FontSize', 11, 'Color', ink);
exportFigure(fig, outBase);
end

% Figure 2 x 2 (tâches x conditions) et rayon maximal
function [fig, lay, rMax] = polarFigure(Opts, grid, name)
rMax = 30 * ceil((max(grid) + 5) / 30);
fig = figure('Color', 'w', 'Position', [80 60 1100 1000], 'Name', name);
if exist('theme', 'file'), theme(fig, 'light'); end
lay = tiledlayout(fig, numel(Opts.Tasks), numel(Opts.Conditions), 'TileSpacing', 'compact', 'Padding', 'compact');
end

% Axe polaire d'une case : secteur -30 à 150 deg (plans observés), 0 à
% droite, sens trigonométrique, repères frontal, scapula (indicatif) et
% sagittal en pointillé, noms des plans dans les graduations
function pax = polarTile(lay, t, k, Opts, rMax)
[~, ~, ink] = style(Opts);
pax = polaraxes(lay); pax.Layout.Tile = (t - 1) * numel(Opts.Conditions) + k; hold(pax, 'on');
refsA = [0 30 90]; refsL = {'frontal', 'scapula', 'sagittal'};
for i = 1:numel(refsA)
    polarplot(pax, deg2rad(refsA(i)) * [1 1], [0 rMax], ':', 'Color', [0.45 0.45 0.45], 'LineWidth', 1);
end
th = -30:30:150;
thl = arrayfun(@(a) sprintf('%d°', a), th, 'UniformOutput', false);
for i = 1:numel(refsA), thl{th == refsA(i)} = sprintf('%d° %s', refsA(i), refsL{i}); end
set(pax, 'ThetaZeroLocation', 'right', 'ThetaDir', 'counterclockwise', 'ThetaLim', [-30 150], ...
    'ThetaTick', th, 'ThetaTickLabel', thl, 'RLim', [0 rMax], 'RTick', 30:30:rMax, 'RAxisLocation', -30, ...
    'FontSize', 8, 'ThetaColor', ink, 'RColor', ink, 'GridColor', [0.8 0.8 0.8], 'GridAlpha', 1);
end

% Trajectoire de montée de chaque épaule (gris) ; n = épaules tracées
function n = greyTrajectories(pax, Y, grid, alpha)
Y = Y(any(~isnan(Y), 2), :); n = size(Y, 1);
for s = 1:n
    ok = ~isnan(Y(s, :));
    polarplot(pax, deg2rad(Y(s, ok)), grid(ok), '-', 'Color', [0.55 0.55 0.55 alpha], 'LineWidth', 0.5);
end
end

% Plan médian à chaque degré d'élévation (au moins minN épaules)
function [md, el] = medianTrajectory(Y, grid, minN)
md = NaN(1, numel(grid));
for j = 1:numel(grid)
    v = Y(~isnan(Y(:, j)), j);
    if numel(v) >= minN, md(j) = quantile7(v, 0.5); end
end
ok = ~isnan(md); md = md(ok); el = grid(ok);
end

function S = rowsOf(Sessions, fr, cd, tk)
S = Sessions(strcmp(Sessions.Repere, fr) & strcmp(Sessions.Condition, cd) & strcmp(Sessions.Tache, tk), :);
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

function s = taskShort(tk)
switch tk
    case 'ANALYTIC1', s = 'sagittale';
    case 'ANALYTIC2', s = 'frontale';
    otherwise,        s = tk;
end
end

function exportFigure(fig, outBase)
exportgraphics(fig, [outBase, '.png'], 'Resolution', 300);
fprintf('Figure exportée : %s.png\n', outBase);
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
