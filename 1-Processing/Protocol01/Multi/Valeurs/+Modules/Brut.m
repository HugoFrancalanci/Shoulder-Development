% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Module « Brut » (paquet Modules) de l'étape 2 (Multi/PLAN_REFONTE.md,
%                phase 2) : code de l'ancienne ComputeRawCurvesFromDatabase.m
%                (en-tête de cette fonction pour le détail du calcul et des
%                sorties), coupé en deux sans changement :
%                  Modules.Brut.epaule(D, ...) : lignes d'une épaule (corps de la
%                    boucle sur la base), appelée par ComputeShoulderValues ;
%                  Modules.Brut.cohorte(P, ...) : sorties de la cohorte (calculs
%                    sur toutes les épaules, Excel, figures) à partir des
%                    parties concaténées (MergeParts).
%                Le nom du module est celui de la source dans resultats.csv.
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

classdef Brut
methods (Static)

    function P = epaule(D)
    % Lignes de résultats des épaules de D (struct Database d'un fichier,
    % une épaule en stockage par projet) : corps de l'ancienne boucle
    % de ComputeRawCurvesFromDatabase.m, sans changement

    tasks      = {'ANALYTIC1', 'ANALYTIC2', 'ANALYTIC3', 'ANALYTIC4'};
    conditions = {'PRE', 'POST'};
    axeLib     = {'X', 'Y', 'Z'};   % position 1, 2, 3 du DOF (ComputeKinematics.m)
    % Articulations du côté de l'épaule (R puis L) ; thorax partagé (Joint 11)
    sideDef = struct('side', {'R', 'L'}, 'jiHT', {1, 6}, 'jiGH', {2, 7}, 'jiST', {3, 8}, ...
                     'cycField', {'rcycle', 'lcycle'});
    arts = {'HT', 'GH', 'ST', 'TX'};

    Curves = struct('Numero', {}, 'PatientID', {}, 'Side', {}, 'Task', {});

    for iP = 1:numel(D)
        d = D(iP);
        if isempty(d.Numero), continue; end   % ligne pré-allouée jamais remplie

        for iC = 1:numel(conditions)
            condition = conditions{iC};
            if ~isfield(d, condition) || ~isstruct(d.(condition)) || ~isfield(d.(condition), 'Trial')
                continue;   % condition non traitée pour ce patient
            end
            Trial = d.(condition).Trial;

            for iT = 1:numel(tasks)
                task = tasks{iT};
                tidx = find(arrayfun(@(x) contains(x.task, task), Trial), 1);
                if isempty(tidx), continue; end
                t = Trial(tidx);

                for iS = 1:numel(sideDef)
                    s = sideDef(iS);
                    if ~ismember(s.side, d.Side), continue; end   % côté de l'épaule seulement
                    sel = BestCycle.select(t, task, s.side);
                    ji  = struct('HT', s.jiHT, 'GH', s.jiGH, 'ST', s.jiST, 'TX', 11);

                    % Ligne de l'épaule et de la tâche (PRE et POST dans la même ligne)
                    ri = find([Curves.Numero] == d.Numero & strcmp({Curves.Side}, s.side) & strcmp({Curves.Task}, task), 1);
                    if isempty(ri)
                        ri = numel(Curves) + 1;
                        Curves(ri).Numero    = d.Numero;
                        Curves(ri).PatientID = d.PatientID;
                        Curves(ri).Side      = s.side;
                        Curves(ri).Task      = task;
                    end

                    for iA = 1:numel(arts)
                        art = arts{iA};
                        for dof = 1:3
                            x = BestCycle.raw(t, ji.(art), dof, s.cycField, strcmp(art, 'TX'));
                            c = BestCycle.curve(x, sel.idx);
                            if numel(c) ~= 101, c = NaN(101, 1); end   % courbe absente ou non normalisée
                            Curves(ri).([art, axeLib{dof}, '_', condition]) = c(:)';
                        end
                    end
                end
            end
        end
    end
    P = struct('nEpaules', numel(D), 'Curves', {Curves});
    end

    function Curves = cohorte(P)
    % Toutes les épaules (P = parties des épaules concaténées, MergeParts) :
    % calculs de cohorte, Excel et figures de l'ancienne
    % ComputeRawCurvesFromDatabase.m, sans changement

    tasks      = {'ANALYTIC1', 'ANALYTIC2', 'ANALYTIC3', 'ANALYTIC4'};
    conditions = {'PRE', 'POST'};
    axeLib     = {'X', 'Y', 'Z'};   % position 1, 2, 3 du DOF (ComputeKinematics.m)
    % Articulations du côté de l'épaule (R puis L) ; thorax partagé (Joint 11)
    sideDef = struct('side', {'R', 'L'}, 'jiHT', {1, 6}, 'jiGH', {2, 7}, 'jiST', {3, 8}, ...
                     'cycField', {'rcycle', 'lcycle'});
    arts = {'HT', 'GH', 'ST', 'TX'};

    Curves = struct('Numero', {}, 'PatientID', {}, 'Side', {}, 'Task', {});

    Curves = P.Curves;
    totalPatients = P.nEpaules; %#ok<NASGU>

    disp(['Données brutes : ', num2str(numel(Curves)), ' lignes épaule x tâche']);

    end

end
end

