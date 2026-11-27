% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Fichiers à lire pour l'étape 2, un par épaule, dans l'ordre
%                des numéros. Remplace les copies locales de
%                discoverDatabaseFiles des fonctions ...FromDatabase.
%                Stockage par projet (DatabaseFile = dossier Patients\) :
%                cycles.mat de chaque épaule (décision 6 de PLAN_REFONTE.md :
%                seul fichier lu par l'étape 2), ou le .mat complet de
%                l'épaule si cycles.mat manque ou est plus ancien que lui
%                (avertissement). Ancien stockage : fichier unique ou parties
%                _partXofY, triées par numéro de partie.
% -------------------------------------------------------------------------
% Inputs  : DatabaseFile (char) dossier Patients\ du projet, ou .mat
%           Quoi         (char, optionnel) 'cycles' (défaut) ou 'complet'
%                        (.mat complets, pour les données hors cycles)
% Outputs : fileList (cell) chemins complets, {} si rien n'est trouvé
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function fileList = ShoulderFiles(DatabaseFile, Quoi)

if nargin < 2 || isempty(Quoi), Quoi = 'cycles'; end
fileList = {};

if isfolder(DatabaseFile)
    dossiers = dir(DatabaseFile);
    dossiers = dossiers([dossiers.isdir] & ~startsWith({dossiers.name}, '.'));
    noms = sort({dossiers.name});
    perimes = {};
    for i = 1:numel(noms)
        dos = fullfile(DatabaseFile, noms{i});
        complet = dir(fullfile(dos, '*.mat'));
        complet = complet(~ismember(lower({complet.name}), {'cycles.mat', 'valeurs.mat'}));
        cyc = dir(fullfile(dos, 'cycles.mat'));
        if strcmp(Quoi, 'cycles') && ~isempty(cyc)
            if ~isempty(complet) && max([complet.datenum]) > cyc.datenum
                perimes{end+1} = noms{i}; %#ok<AGROW>
                fileList{end+1} = fullfile(dos, complet(1).name); %#ok<AGROW>
            else
                fileList{end+1} = fullfile(dos, 'cycles.mat'); %#ok<AGROW>
            end
        elseif ~isempty(complet)
            fileList{end+1} = fullfile(dos, complet(1).name); %#ok<AGROW>
        end
    end
    if ~isempty(perimes)
        warning('ShoulderFiles:cyclesPerime', ['cycles.mat plus ancien que le .mat de l''épaule (%d épaules, ', ...
            'ex. %s) : .mat complet lu ; refaire cycles.mat avec WriteCyclesFile.'], numel(perimes), perimes{1});
    end
    return;
end

[dbFolder, dbName, dbExt] = fileparts(DatabaseFile);
parts = dir(fullfile(dbFolder, [dbName, '_part*of*', dbExt]));
if isempty(parts)
    if isfile(DatabaseFile), fileList = {DatabaseFile}; end
    return;
end
% Tri par numéro de partie (part10 après part9)
partNum = zeros(numel(parts), 1);
for i = 1:numel(parts)
    tok = regexp(parts(i).name, '_part(\d+)of\d+', 'tokens', 'once');
    partNum(i) = str2double(tok{1});
end
[~, order] = sort(partNum);
fileList = fullfile({parts(order).folder}, {parts(order).name});
end
