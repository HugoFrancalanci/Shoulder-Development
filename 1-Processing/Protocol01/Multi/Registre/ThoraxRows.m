% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Thorax en élévation pour le registre (sources « Thorax » et
%                « ThoraxAsym » de resultats.csv) : passe les feuilles
%                Thorax_Flexion_Signed et _Asym de Posture_Summary.xlsx (3e et
%                4e sorties de Modules.Posture.cohorte, une ligne par épaule)
%                en lignes par tâche et examen, avec les mêmes noms que le
%                registre lisait dans l'Excel avant la phase 3 de
%                PLAN_REFONTE.md : analytic1_TXflex_Start_Pre -> tâche
%                ANALYTIC1, examen PRE, variable TXflex_Start. Épaules
%                asymptomatiques : examen = colonne Condition.
% -------------------------------------------------------------------------
% Inputs  : W    (struct array) ThxFlex ou ThxFlexAsym
%           Asym (logical) true pour ThxFlexAsym
% Outputs : R (struct array) Numero, PatientID, Side, Task, Condition et une
%           variable par champ (TXflex_Start ... TXlat_Max)
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function R = ThoraxRows(W, Asym)

R = struct([]);
if isempty(W), return; end
champs = fieldnames(W);
tok = regexp(champs, '^analytic(\d)_(TX\w+?)_(Start|AtPeak|Change|Min|Max|nCycles)_(Pre|Post|Asym)$', 'tokens', 'once');
garde = find(~cellfun(@isempty, tok));
for i = 1:numel(W)
    groupes = {};   % clés tâche|examen dans l'ordre des colonnes
    lignes = struct([]);
    for k = garde(:)'
        t = tok{k};
        tache = ['ANALYTIC', t{1}];
        if Asym, examen = upper(char(W(i).Condition)); else, examen = upper(t{4}); end
        cle = [tache, '|', examen];
        j = find(strcmp(groupes, cle), 1);
        if isempty(j)
            groupes{end+1} = cle; %#ok<AGROW>
            j = numel(groupes);
            l = struct('Numero', W(i).Numero, 'PatientID', W(i).PatientID, 'Side', W(i).Side, ...
                'Task', tache, 'Condition', examen);
            if isempty(lignes), lignes = l; else, lignes(j).Numero = l.Numero; lignes(j).PatientID = l.PatientID; ...
                    lignes(j).Side = l.Side; lignes(j).Task = l.Task; lignes(j).Condition = l.Condition; end
        end
        lignes(j).([t{2}, '_', t{3}]) = W(i).(champs{k});
    end
    if isempty(R), R = lignes; else, R = [R, lignes]; end %#ok<AGROW>
end
end
