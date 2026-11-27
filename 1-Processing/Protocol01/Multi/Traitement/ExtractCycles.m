% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Extrait d'une épaule lu par l'étape 2 (cycles.mat, décision
%                6 de Multi/PLAN_REFONTE.md). Garde Numero, PatientID, Side
%                et, pour PRE et POST, Patient, Session, Pathology, Date ;
%                dans Trial seulement task et, pour chaque Joint, les cycles
%                Euler.rcycle/.lcycle, QuatAngle.rcycle/.lcycle et
%                PostureSummary. Phase 0 : 2,4 Mo au lieu de 77 à 110 Mo,
%                valeurs identiques (tolérance 0) sur 5 épaules. Le .mat
%                complet de l'épaule reste la sortie de l'étape 1.
% -------------------------------------------------------------------------
% Inputs  : Database (struct array) d'un .mat d'épaule (section 1 de
%           MAIN_MULTI.m)
% Outputs : Database (struct array) même structure, Trial réduit
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function Database = ExtractCycles(Database)

for i = 1:numel(Database)
    for c = {'PRE', 'POST'}
        if ~isfield(Database(i), c{1}) || ~isstruct(Database(i).(c{1})) || ~isfield(Database(i).(c{1}), 'Trial')
            continue;
        end
        T = Database(i).(c{1}).Trial;
        TR = struct('task', {T.task});
        for k = 1:numel(T)
            JR = struct('Euler', {}, 'QuatAngle', {}, 'PostureSummary', {});
            if isfield(T, 'Joint')
                J = T(k).Joint;
                for j = 1:numel(J)
                    e = struct('rcycle', [], 'lcycle', []); q = e; ps = [];
                    if isfield(J, 'Euler') && isstruct(J(j).Euler)
                        if isfield(J(j).Euler, 'rcycle'), e.rcycle = J(j).Euler.rcycle; end
                        if isfield(J(j).Euler, 'lcycle'), e.lcycle = J(j).Euler.lcycle; end
                    end
                    if isfield(J, 'QuatAngle') && isstruct(J(j).QuatAngle)
                        if isfield(J(j).QuatAngle, 'rcycle'), q.rcycle = J(j).QuatAngle.rcycle; end
                        if isfield(J(j).QuatAngle, 'lcycle'), q.lcycle = J(j).QuatAngle.lcycle; end
                    end
                    if isfield(J, 'PostureSummary'), ps = J(j).PostureSummary; end
                    JR(j).Euler = e; JR(j).QuatAngle = q; JR(j).PostureSummary = ps;
                end
            end
            TR(k).Joint = JR;
        end
        Database(i).(c{1}).Trial = TR;
    end
end
end
