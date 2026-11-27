% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Version du code de chaque étape (Multi/PLAN_REFONTE.md,
%                phase 4) : empreinte SHA-256 des fichiers .m qu'elle
%                utilise, lignes de commentaire et lignes vides retirées (un
%                commentaire modifié ne refait pas le calcul), plus le commit
%                git du dépôt (pour la recette, pas pour la décision).
%                  Etape1 : Protocol01\Core, Init, IO, Multi\Traitement,
%                    userCommands.txt (réglages du traitement, dont le centre
%                    de rotation) et les .m de 1-Processing\dependencies ;
%                  Familles : une empreinte par module de l'étape 2
%                    (Valeurs\+Modules\<Famille>.m) combinée avec les fichiers
%                    communs de Valeurs\ et Traitement\ComputePatientInfos.m
%                    (lu par Eligibilite) : changer Modules\Posture.m ne refait
%                    que la famille Posture.
% -------------------------------------------------------------------------
% Inputs  : Toolbox (char) dossier Protocol01
% Outputs : V (struct) Etape1 (char), Familles (struct, un champ par
%           famille), Commit (char), Modifie (logical, code non commité)
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function V = CodeVersion(Toolbox)

multi = fullfile(Toolbox, 'Multi');
f1 = [listeM(fullfile(Toolbox, 'Core')), listeM(fullfile(Toolbox, 'Init')), listeM(fullfile(Toolbox, 'IO')), ...
      listeM(fullfile(multi, 'Traitement')), {fullfile(Toolbox, 'userCommands.txt')}, ...
      listeM(fullfile(fileparts(Toolbox), 'dependencies'))];
V.Etape1 = empreinte(f1);

communs = [listeM(fullfile(multi, 'Valeurs'), false), {fullfile(multi, 'Traitement', 'ComputePatientInfos.m')}];
hCommuns = empreinte(communs);
V.Familles = struct();
mods = dir(fullfile(multi, 'Valeurs', '+Modules', '*.m'));
for i = 1:numel(mods)
    [~, nom] = fileparts(mods(i).name);
    V.Familles.(nom) = empreinte({fullfile(mods(i).folder, mods(i).name)}, hCommuns);
end

V.Commit = ''; V.Modifie = true;
try
    [st, out] = system(sprintf('git -C "%s" rev-parse --short HEAD', Toolbox));
    if st == 0, V.Commit = strtrim(out); end
    [st, out] = system(sprintf('git -C "%s" status --porcelain', Toolbox));
    V.Modifie = st ~= 0 || ~isempty(strtrim(out));
catch
end
end

% =========================================================================
function f = listeM(dossier, recursif)
% Fichiers .m d'un dossier (et de ses sous-dossiers si recursif), triés
if nargin < 2, recursif = true; end
if ~isfolder(dossier), f = {}; return; end
if recursif, d = dir(fullfile(dossier, '**', '*.m')); else, d = dir(fullfile(dossier, '*.m')); end
f = sort(fullfile({d.folder}, {d.name}));
end

function h = empreinte(fichiers, prefixe)
% SHA-256 du contenu utile des fichiers (sans commentaires ni lignes vides),
% précédé du nom de chaque fichier relatif à 1-Processing
if nargin < 2, prefixe = ''; end
md = java.security.MessageDigest.getInstance('SHA-256');
ajouter(md, prefixe);
for i = 1:numel(fichiers)
    f = fichiers{i};
    if ~isfile(f), continue; end
    t = fileread(f);
    l = strsplit(strrep(t, sprintf('\r'), ''), newline);
    l = strtrim(l);
    l = l(~cellfun(@isempty, l) & ~startsWith(l, '%'));
    [~, nom, ext] = fileparts(f);
    ajouter(md, [nom, ext, newline, strjoin(l, newline), newline]);
end
h = lower(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2)', 1, []));
end

function ajouter(md, texte)
% Texte en UTF-8, passé à Java en octets signés (int8)
o = typecast(uint8(unicode2native(char(texte), 'UTF-8')), 'int8');
if ~isempty(o), md.update(o); end
end
