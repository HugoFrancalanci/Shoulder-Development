% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   État de calcul d'une épaule (etat.json de son dossier,
%                Multi/PLAN_REFONTE.md phase 4) et règles de recalcul :
%                  - étape 1 refaite si les sources de ses séances (taille et
%                    date de chaque C3D de Processed\, de Session.xlsx et du
%                    .mat des bornes des cycles) ou la version du code de
%                    l'étape 1 ont changé, ou si .mat / cycles.mat manquent ;
%                  - étape 2 refaite, famille par famille, si l'étape 1 a été
%                    refaite (cycles.mat changé), si la version du module ou
%                    les options (épaules asymptomatiques, seuil SCoRE) ont
%                    changé, ou si valeurs.mat manque.
%                Appels :
%                  S = ShoulderState('lire', Dossier)
%                  ShoulderState('ecrire', Dossier, S)
%                  Src = ShoulderState('sources', {SeancePre, SeancePost})
%                  [refaire, raison] = ShoulderState('etape1', Dossier, Src, Version)
%                  [familles, raison] = ShoulderState('etape2', Dossier, Version, OptsEmpreinte)
% -------------------------------------------------------------------------
% Inputs/Outputs : voir les appels ci-dessus. Version = sortie de
%                  CodeVersion ; OptsEmpreinte (char) empreinte des options
%                  de l'étape 2.
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function varargout = ShoulderState(action, varargin)

switch action
    case 'lire'
        varargout{1} = lire(varargin{1});
    case 'ecrire'
        ecrire(varargin{1}, varargin{2});
    case 'sources'
        varargout{1} = sources(varargin{1});
    case 'etape1'
        [varargout{1}, varargout{2}] = etape1(varargin{:});
    case 'etape2'
        [varargout{1}, varargout{2}] = etape2(varargin{:});
    otherwise
        error('ShoulderState:action', 'Action inconnue : %s', action);
end
end

% =========================================================================
function S = lire(dossier)
S = struct();
f = fullfile(dossier, 'etat.json');
if ~isfile(f), return; end
try
    S = jsondecode(fileread(f));
catch
    S = struct();
end
end

function ecrire(dossier, S)
if ~isfolder(dossier), mkdir(dossier); end
fid = fopen(fullfile(dossier, 'etat.json'), 'w', 'n', 'UTF-8');
fprintf(fid, '%s', jsonencode(S, 'PrettyPrint', true));
fclose(fid);
end

function Src = sources(seances)
% Fichiers lus par runProtocol01 pour chaque séance : Processed\*.c3d,
% Session.xlsx et .mat des bornes des cycles (dossier de la séance)
Src = struct('fichier', {}, 'octets', {}, 'date', {});
for i = 1:numel(seances)
    s = seances{i};
    if isempty(s) || ~isfolder(s), continue; end
    [~, nomSeance] = fileparts(s);
    d = [dir(fullfile(s, 'Processed', '*.c3d')); dir(fullfile(s, 'Session.xlsx')); dir(fullfile(s, '*.mat'))];
    for k = 1:numel(d)
        rel = strrep(fullfile(nomSeance, strrep(d(k).folder, s, ''), d(k).name), '\', '/');
        Src(end+1) = struct('fichier', regexprep(rel, '/+', '/'), 'octets', d(k).bytes, ...
            'date', char(datetime(d(k).datenum, 'ConvertFrom', 'datenum', 'Format', 'yyyy-MM-dd''T''HH:mm:ss'))); %#ok<AGROW>
    end
end
[~, o] = sort({Src.fichier}); Src = Src(o);
end

function [refaire, raison] = etape1(dossier, Src, Version)
S = lire(dossier);
refaire = true;
if ~isfield(S, 'etape1') || ~isfield(S.etape1, 'code')
    raison = 'pas d''état'; return;
end
if ~strcmp(S.etape1.code, Version.Etape1)
    raison = 'code de l''étape 1 changé'; return;
end
if ~isfield(S, 'sources') || ~memesSources(S.sources, Src)
    raison = 'sources changées'; return;
end
if isempty(fichierComplet(dossier)) || ~isfile(fullfile(dossier, 'cycles.mat'))
    raison = '.mat manquant'; return;
end
refaire = false; raison = '';
end

function [familles, raison] = etape2(dossier, Version, OptsEmpreinte)
% Familles à refaire ({} = rien) ; raison du premier changement trouvé
S = lire(dossier);
toutes = fieldnames(Version.Familles)';
c = dir(fullfile(dossier, 'cycles.mat'));
cyc = '';
if ~isempty(c), cyc = sprintf('%d|%s', c.bytes, char(datetime(c.datenum, 'ConvertFrom', 'datenum', 'Format', 'yyyy-MM-dd''T''HH:mm:ss'))); end
if ~isfield(S, 'etape2') || ~isfile(fullfile(dossier, 'valeurs.mat'))
    familles = toutes; raison = 'pas de valeurs'; return;
end
if ~isfield(S.etape2, 'cycles') || ~strcmp(S.etape2.cycles, cyc)
    familles = toutes; raison = 'cycles.mat changé'; return;
end
if ~isfield(S.etape2, 'options') || ~strcmp(S.etape2.options, OptsEmpreinte)
    familles = toutes; raison = 'options changées'; return;
end
familles = {};
for f = toutes
    if ~isfield(S.etape2, 'familles') || ~isfield(S.etape2.familles, f{1}) || ~strcmp(S.etape2.familles.(f{1}), Version.Familles.(f{1}))
        familles{end+1} = f{1}; %#ok<AGROW>
    end
end
raison = '';
if ~isempty(familles), raison = ['code changé : ', strjoin(familles, ', ')]; end
end

function tf = memesSources(a, b)
tf = numel(a) == numel(b);
if ~tf, return; end
if isempty(a), return; end
a = a(:)'; b = b(:)';
tf = isequal({a.fichier}, {b.fichier}) && isequal([a.octets], [b.octets]) && isequal({a.date}, {b.date});
end

function f = fichierComplet(dossier)
d = dir(fullfile(dossier, '*.mat'));
d = d(~ismember(lower({d.name}), {'cycles.mat', 'valeurs.mat'}));
f = '';
if ~isempty(d), f = fullfile(dossier, d(1).name); end
end
