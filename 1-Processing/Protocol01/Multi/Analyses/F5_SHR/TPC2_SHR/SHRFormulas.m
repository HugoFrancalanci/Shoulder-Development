% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Outils de calcul des formules de SHR (scapulohumeral rhythm)
%                de la scoping review, analyses propres au projet TPC2
%                (facteur 5). Le registre ne garde que le SHR de
%                Robert-Lachaine (Core/SHR/ComputeSHR.m, Modules.SHR).
%                Détail des familles et des formats : en-tête de
%                SHRReportingPost. rangeNames et intervals (plages et
%                intervalles de la comparaison PRE / POST préliminaire,
%                TestSHRFormulas) retirés le 02.12.2026 avec elle.
% -------------------------------------------------------------------------
% Usage   : v = SHRFormulas.atAngle(ht, x, theta, ip)
%           r = SHRFormulas.ratio(num, den, minDelta)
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

end
end
