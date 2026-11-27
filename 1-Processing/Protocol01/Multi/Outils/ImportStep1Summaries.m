% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Reprise, une fois, des sorties de la section 1 d'un run fait
%                avant la phase 3 de PLAN_REFONTE.md : la disponibilité des
%                données et les infos de chaque épaule, gardées dans
%                progress.mat du projet (DataAvailPerPatient, PatientInfos),
%                sont écrites dans le cycles.mat de l'épaule (variables
%                Disponibilite et InfosPatient), comme le fait désormais la
%                section 1. L'épaule d'une ligne est retrouvée par le numéro et
%                l'ID de sa première ligne de disponibilité (dossier
%                <n°>_<ID>_<côté>). Les .mat complets ne sont pas touchés.
% -------------------------------------------------------------------------
% Inputs  : ProjectFolder (char) dossier du projet (progress.mat, Patients\)
% Outputs : n (double) nombre de cycles.mat complétés
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function n = ImportStep1Summaries(ProjectFolder)

P = load(fullfile(ProjectFolder, 'progress.mat'), 'DataAvailPerPatient', 'PatientInfos');
dossiers = dir(fullfile(ProjectFolder, 'Patients'));
dossiers = {dossiers([dossiers.isdir] & ~startsWith({dossiers.name}, '.')).name};
n = 0; sans = 0;
for iP = 1:numel(P.DataAvailPerPatient)
    a = P.DataAvailPerPatient{iP};
    if isempty(a) || isempty(a(1).Numero), sans = sans + 1; continue; end
    prefixe = sprintf('%03d_%s_', a(1).Numero, strtrim(num2str(a(1).ID)));
    d = dossiers(startsWith(dossiers, prefixe));
    if numel(d) ~= 1, warning('ImportStep1Summaries:dossier', 'Dossier introuvable ou ambigu : %s*', prefixe); continue; end
    f = fullfile(ProjectFolder, 'Patients', d{1}, 'cycles.mat');
    if ~isfile(f), warning('ImportStep1Summaries:cycles', 'cycles.mat absent : %s (WriteCyclesFile d''abord)', f); continue; end
    Disponibilite = a; InfosPatient = P.PatientInfos(iP); %#ok<NASGU>
    save(f, 'Disponibilite', 'InfosPatient', '-append');
    n = n + 1;
end
fprintf('ImportStep1Summaries : %d cycles.mat complétés (%d lignes sans disponibilité)\n', n, sans);
end
