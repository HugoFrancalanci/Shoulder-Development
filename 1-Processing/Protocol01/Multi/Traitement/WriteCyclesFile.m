% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Écrit cycles.mat (ExtractCycles) à côté du .mat complet
%                d'une épaule, ou de chaque épaule d'un dossier Patients\ :
%                pour les .mat écrits avant la phase 2 de PLAN_REFONTE.md
%                (la section 1 de MAIN_MULTI.m écrit désormais les deux).
%                Un cycles.mat déjà plus récent que son .mat est gardé, sauf
%                si Force = true ; ses variables Disponibilite et
%                InfosPatient (section 1) sont gardées.
% -------------------------------------------------------------------------
% Inputs  : Cible (char) .mat complet d'une épaule, ou dossier Patients\
%           Force (logical, optionnel) réécrit même si cycles.mat est à jour
% Outputs : Ecrits (cell) cycles.mat écrits
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function Ecrits = WriteCyclesFile(Cible, Force)

if nargin < 2, Force = false; end
if isfolder(Cible)
    fichiers = ShoulderFiles(Cible, 'complet');
else
    fichiers = {Cible};
end
Ecrits = {};
t0 = tic;
for i = 1:numel(fichiers)
    f = fichiers{i};
    dest = fullfile(fileparts(f), 'cycles.mat');
    src = dir(f); cyc = dir(dest);
    if ~Force && ~isempty(cyc) && cyc.datenum >= src.datenum, continue; end
    S = load(f, 'Database');
    Database = ExtractCycles(S.Database); %#ok<NASGU>
    % disponibilité et infos de l'épaule (section 1) : gardées si déjà dans cycles.mat
    garder = {};
    if ~isempty(cyc), garder = intersect({'Disponibilite', 'InfosPatient'}, who('-file', dest)); end
    if ~isempty(garder), A = load(dest, garder{:}); end
    save(dest, 'Database', '-v7.3', '-nocompression');
    if ~isempty(garder), save(dest, '-struct', 'A', '-append'); end
    Ecrits{end+1} = dest; %#ok<AGROW>
end
fprintf('cycles.mat : %d écrits sur %d épaules (%.0f s)\n', numel(Ecrits), numel(fichiers), toc(t0));
end
