% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Outils de calcul des formules de SHR (scapulohumeral rhythm)
%                de la scoping review, analyses propres au projet TPC2
%                (facteur 5), sortis de TestSHRFormulas le 29.11.2026 sans
%                changement (sorties de TestSHRFormulas identiques). Le
%                registre ne garde que le SHR de Robert-Lachaine
%                (Core/SHR/ComputeSHR.m, Modules.SHR). Détail des familles,
%                plages et intervalles : en-tête de TestSHRFormulas.
% -------------------------------------------------------------------------
% Usage   : [sfx, lbl] = SHRFormulas.rangeNames(R)
%           v = SHRFormulas.atAngle(ht, x, theta, ip)
%           r = SHRFormulas.ratio(num, den, minDelta)
%           I = SHRFormulas.intervals(h, g, s, h0, g0, s0, Opts)
% -------------------------------------------------------------------------
% Dependencies : None
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

classdef SHRFormulas
methods (Static)

function [sfx, lbl] = rangeNames(R)
% Suffixe de colonne et libellé de chaque plage [début fin] (NaN = repos /
% maximum individuel) : [NaN NaN] -> '_rest_max', 'rest–individual max' ;
% [NaN 90] -> '_rest_90', 'rest–90°' ; [20 120] -> '_20_120', '20–120°'
sfx = cell(1, size(R, 1)); lbl = sfx;
for r = 1:size(R, 1)
    if isnan(R(r, 1)), s0 = 'rest'; l0 = 'rest'; else, s0 = sprintf('%d', R(r, 1)); l0 = s0; end
    if isnan(R(r, 2)), s1 = 'max'; l1 = 'individual max'; else, s1 = sprintf('%d', R(r, 2)); l1 = [s1, '°']; end
    sfx{r} = ['_', s0, '_', s1];
    lbl{r} = [l0, '–', l1];
end
end

function v = atAngle(ht, x, theta, ip)
% Valeur de x quand HT franchit l'angle theta sur la montée (points 1 à ip),
% interpolation linéaire entre les deux points encadrants ; NaN si HT part
% déjà au-dessus de theta ou ne l'atteint pas avant le pic
v = NaN;
i = find(ht(1:ip) >= theta, 1);
if isempty(i) || i == 1, return; end
f = (theta - ht(i - 1)) / (ht(i) - ht(i - 1));
v = x(i - 1) + f * (x(i) - x(i - 1));
end

function r = ratio(num, den, minDelta)
% Ratio num / den, NaN si |den| < minDelta
if abs(den) < minDelta, r = NaN; else, r = num / den; end
end

function I = intervals(h, g, s, h0, g0, s0, o)
% Intervalles d'analyse sur la montée (h, g, s du repos au pic, GH et ST
% orientés ; h0, g0, s0 = repos), A (GH:ST) et B (TH:ST) :
%   Areg, Breg : pente de régression GH(ST) et HT(ST) ;
%   Ainc, Binc : moyenne des ratios par incréments de 10 deg (IncEdges) ;
%   rows {Interval, Family, From, To, Value} (From NaN = repos) :
%   increments (IncEdges), brackets (Brackets), cumulative (du repos à
%   chaque angle de Grid), continuous (rapport des dérivées de polynômes de
%   degré ContDegree de GH(HT) et ST(HT), vide si |dST/dHT| < ContMinSlope).
I = struct('Areg', NaN, 'Breg', NaN, 'Ainc', NaN, 'Binc', NaN, 'rows', {cell(0, 5)});
ip = numel(h);
if max(s) - min(s) >= o.MinDelta
    pA = polyfit(s, g, 1); pB = polyfit(s, h, 1);
    I.Areg = pA(1); I.Breg = pB(1);
end
allAng = unique([o.IncEdges, o.Brackets, o.Grid]);
G = arrayfun(@(a) SHRFormulas.atAngle(h, g, a, ip), allAng);
S = arrayfun(@(a) SHRFormulas.atAngle(h, s, a, ip), allAng);
at = @(a) find(allAng == a, 1);
R = cell(0, 5);
specs = {'increments', o.IncEdges; 'brackets', o.Brackets};
inc = NaN(0, 2);
for sp = 1:size(specs, 1)
    e = specs{sp, 2};
    for k = 1:numel(e) - 1
        i0 = at(e(k)); i1 = at(e(k + 1));
        if isnan(S(i0)) || isnan(S(i1)), continue; end
        dS = S(i1) - S(i0);
        a = SHRFormulas.ratio(G(i1) - G(i0), dS, o.MinDelta); b = SHRFormulas.ratio(e(k + 1) - e(k), dS, o.MinDelta);
        R(end + 1, :) = {specs{sp, 1}, 'A', e(k), e(k + 1), a}; %#ok<AGROW>
        R(end + 1, :) = {specs{sp, 1}, 'B', e(k), e(k + 1), b}; %#ok<AGROW>
        if sp == 1, inc(end + 1, :) = [a b]; end %#ok<AGROW>
    end
end
if ~isempty(inc), I.Ainc = mean(inc(:, 1), 'omitnan'); I.Binc = mean(inc(:, 2), 'omitnan'); end
for a = o.Grid
    ia = at(a);
    if isnan(S(ia)), continue; end
    R(end + 1, :) = {'cumulative', 'A', NaN, a, SHRFormulas.ratio(G(ia) - g0, S(ia) - s0, o.MinDelta)}; %#ok<AGROW>
    R(end + 1, :) = {'cumulative', 'B', NaN, a, SHRFormulas.ratio(a - h0, S(ia) - s0, o.MinDelta)}; %#ok<AGROW>
end
if ip >= o.ContDegree + 2 && max(h) - min(h) >= 10
    [pg, ~, mu] = polyfit(h, g, o.ContDegree);
    [ps, ~, ~]  = polyfit(h, s, o.ContDegree);   % même centrage mu (même h)
    for a = o.Grid
        if a <= h(1) || a > max(h), continue; end
        z  = (a - mu(1)) / mu(2);
        dg = polyval(polyder(pg), z) / mu(2);
        dsv = polyval(polyder(ps), z) / mu(2);
        if abs(dsv) < o.ContMinSlope, va = NaN; vb = NaN; else, va = dg / dsv; vb = 1 / dsv; end
        R(end + 1, :) = {'continuous', 'A', a, a, va}; %#ok<AGROW>
        R(end + 1, :) = {'continuous', 'B', a, a, vb}; %#ok<AGROW>
    end
end
I.rows = R;
end

end
end
