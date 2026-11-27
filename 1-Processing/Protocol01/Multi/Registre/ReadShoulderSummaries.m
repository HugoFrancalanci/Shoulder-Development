% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Disponibilité des données de toutes les épaules, gardée par
%                la section 1 de MAIN_MULTI.m dans le cycles.mat de chaque
%                épaule (variable Disponibilite, lignes de
%                ComputeDataAvailability Pre puis Post), dans l'ordre des
%                fichiers (numéros). Une épaule sans cette variable est
%                signalée et absente de controles.csv.
% -------------------------------------------------------------------------
% Inputs  : Fichiers (cell) cycles.mat des épaules (ShoulderFiles)
% Outputs : Disponibilite (struct array) lignes de toutes les épaules
%           Infos (struct array) InfosPatient de chaque épaule (même ordre)
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function [Disponibilite, Infos] = ReadShoulderSummaries(Fichiers)

Disponibilite = struct([]); Infos = struct([]);
manque = {};
for i = 1:numel(Fichiers)
    f = Fichiers{i};
    vars = who('-file', f);
    if ~ismember('Disponibilite', vars)
        [~, dos] = fileparts(fileparts(f)); manque{end+1} = dos; %#ok<AGROW>
        continue;
    end
    S = load(f, 'Disponibilite');
    if isempty(S.Disponibilite), continue; end
    if isempty(Disponibilite), Disponibilite = S.Disponibilite(:)'; else, Disponibilite = [Disponibilite, S.Disponibilite(:)']; end %#ok<AGROW>
    if nargout > 1 && ismember('InfosPatient', vars)
        I = load(f, 'InfosPatient');
        if isempty(Infos), Infos = I.InfosPatient; else, Infos(end+1) = I.InfosPatient; end %#ok<AGROW>
    end
end
if ~isempty(manque)
    warning('ReadShoulderSummaries:manque', ['%d épaules sans disponibilité dans cycles.mat (ex. %s) : ', ...
        'absentes de controles.csv ; relancer la section 1 pour elles ou ImportStep1Summaries.'], numel(manque), manque{1});
end
end
