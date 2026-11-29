% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Étape 2 pour une épaule (Multi/PLAN_REFONTE.md, phase 2) :
%                charge son fichier une seule fois (cycles.mat, voir
%                ShoulderFiles) et appelle Modules.<Famille>.epaule pour
%                chaque famille de valeurs demandée (toutes par défaut). Les
%                sorties de la cohorte sont ensuite faites par
%                Modules.<Famille>.cohorte sur les parties de toutes les
%                épaules concaténées (MergeParts), dans la section 2 de
%                MAIN_MULTI.m. Appelée dans un parfor (une épaule par
%                itération), directement ou par UpdateShoulderValues
%                (recalcul sur changement, phase 4).
% -------------------------------------------------------------------------
% Inputs  : ShoulderFile (char) cycles.mat ou .mat complet de l'épaule
%           Opts (struct) AsymptomaticSelection (userCommands_Multi.m),
%                ThresholdMM (seuil SCoRE, défaut 30)
%           Familles (cell, optionnel) familles à calculer (défaut : toutes)
% Outputs : V (struct) une partie par famille calculée (champs = sources du
%           registre) : QualiteCoR, QualiteCourbes, Eligibilite, Clinique,
%           Fonctionnel, Brut, Quaternion, Posture ; Fichier, Duree_s
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function V = ComputeShoulderValues(ShoulderFile, Opts, Familles)

if nargin < 2, Opts = struct(); end
if nargin < 3 || isempty(Familles)
    Familles = {'QualiteCoR', 'QualiteCourbes', 'Eligibilite', 'Clinique', 'Fonctionnel', 'Brut', 'Quaternion', 'Posture', 'SHR'};
end
if ~isfield(Opts, 'AsymptomaticSelection'), Opts.AsymptomaticSelection = {}; end
if ~isfield(Opts, 'ThresholdMM') || isempty(Opts.ThresholdMM), Opts.ThresholdMM = 30; end
t0 = tic;
D = LoadShoulders(ShoulderFile);
oA = struct('AsymptomaticSelection', {Opts.AsymptomaticSelection});

V = struct();
for f = Familles
    switch f{1}
        case 'QualiteCoR',     V.QualiteCoR     = Modules.QualiteCoR.epaule(D, Opts.ThresholdMM, oA);
        case 'QualiteCourbes', V.QualiteCourbes = Modules.QualiteCourbes.epaule(D, oA);
        case 'Eligibilite',    V.Eligibilite    = Modules.Eligibilite.epaule(D);
        case 'Clinique',       V.Clinique       = Modules.Clinique.epaule(D, oA);
        case 'Fonctionnel',    V.Fonctionnel    = Modules.Fonctionnel.epaule(D, oA);
        case 'Brut',           V.Brut           = Modules.Brut.epaule(D);
        case 'Quaternion',     V.Quaternion     = Modules.Quaternion.epaule(D);
        case 'Posture',        V.Posture        = Modules.Posture.epaule(D, oA);
        case 'SHR',            V.SHR            = Modules.SHR.epaule(D, ShoulderFile);
        otherwise, error('ComputeShoulderValues:famille', 'Famille inconnue : %s', f{1});
    end
end
V.Fichier = ShoulderFile;
V.Duree_s = toc(t0);
end
