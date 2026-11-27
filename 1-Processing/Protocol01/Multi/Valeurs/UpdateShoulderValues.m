% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Étape 2 d'une épaule avec recalcul sur changement
%                (Multi/PLAN_REFONTE.md, phase 4) : refait seulement les
%                familles demandées (ShoulderState('etape2') ou recalcul
%                forcé), reprend les autres dans valeurs.mat, puis écrit
%                valeurs.mat et la partie etape2 de etat.json (empreinte de
%                cycles.mat, options, version de chaque famille).
% -------------------------------------------------------------------------
% Inputs  : ShoulderFile (char) cycles.mat de l'épaule (ShoulderFiles)
%           Opts (struct) options de ComputeShoulderValues
%           Version (struct) CodeVersion
%           OptsEmpreinte (char) empreinte des options
%           Familles (cell) familles à refaire ({} : tout reprendre)
% Outputs : V (struct) parties de l'épaule (comme ComputeShoulderValues)
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function V = UpdateShoulderValues(ShoulderFile, Opts, Version, OptsEmpreinte, Familles)

dossier = fileparts(ShoulderFile);
fv = fullfile(dossier, 'valeurs.mat');
toutes = fieldnames(Version.Familles)';
if isempty(Familles)
    S = load(fv, 'V'); V = S.V;
    return;
end
V = struct();
if numel(Familles) < numel(toutes) && isfile(fv)
    S = load(fv, 'V'); V = S.V;
end
N = ComputeShoulderValues(ShoulderFile, Opts, Familles);
for f = Familles, V.(f{1}) = N.(f{1}); end
V.Fichier = N.Fichier; V.Duree_s = N.Duree_s;
save(fv, 'V');

E = ShoulderState('lire', dossier);
c = dir(ShoulderFile);
E.etape2 = struct('cycles', sprintf('%d|%s', c.bytes, char(datetime(c.datenum, 'ConvertFrom', 'datenum', 'Format', 'yyyy-MM-dd''T''HH:mm:ss'))), ...
    'options', OptsEmpreinte, 'familles', Version.Familles, 'refaites', {Familles}, ...
    'commit', Version.Commit, 'code_modifie_non_commite', Version.Modifie, ...
    'date', char(datetime('now', 'Format', 'yyyy-MM-dd''T''HH:mm:ss')), 'duree_s', N.Duree_s);
ShoulderState('ecrire', dossier, E);
end
