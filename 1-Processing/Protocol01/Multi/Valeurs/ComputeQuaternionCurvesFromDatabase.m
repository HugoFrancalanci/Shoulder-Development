% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Angles 3D pour le registre (Registre_Epaule) : angle de
%                rotation total issu des quaternions (Joint(i).QuatAngle,
%                Protocol01/Core/ComputeQuaternionKinematics.m), sur le
%                cycle retenu de chaque tâche, depuis la base du projet.
%                Angle total de l'orientation relative des deux segments
%                (0 à 180 deg), sans séquence d'Euler : pas de blocage de
%                cardan, pas de signe (c'est une grandeur), un seul nombre
%                par instant au lieu de trois angles. Complément des
%                décompositions Clinique et Fonctionnel (angles d'Euler).
%                Articulations : HT (Joint 1 / 6), GH (2 / 7), ST (3 / 8),
%                thorax (11, partagé, repli sur l'autre champ de cycles
%                comme BestCycle.raw) et HG (12 / 13). Correction du côté
%                gauche déjà faite dans ComputeKinematics.m (HT, ST, HG).
%                Cycle retenu : BestCycle.select (le même que les
%                décompositions), 101 points.
%                Valeurs : amplitude <ART>_<C>_deg = max - min sur le cycle
%                retenu (BestCycle.range) ; pic <ART>_<C>_max_deg = angle
%                total atteint (BestCycle.peak).
%
%                Callable à tout moment depuis la fenêtre de commande :
%                  [QuatRes, QuatCurves] = ComputeQuaternionCurvesFromDatabase(DatabaseFile)
%                puis RegTables.Quaternion / RegCourbes.Quaternion avant
%                ExportRegistre (section « Registre » de MAIN_MULTI.m).
% -------------------------------------------------------------------------
% Inputs  : DatabaseFile (char) dossier Patients\ du projet (un .mat par
%                        épaule) ou PatientDatabase.mat et ses parties
% Outputs : Results (struct array) une ligne par épaule et par tâche :
%           Numero, PatientID, Side, Task, <ART>_<PRE|POST>_deg et
%           <ART>_<PRE|POST>_max_deg (ART = HT, GH, ST, TX, HG)
%           Curves  (struct array, même indexation) : <ART>_<PRE|POST>,
%           101 points
% -------------------------------------------------------------------------
% Dependencies : BestCycle.m
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function [Results, Curves] = ComputeQuaternionCurvesFromDatabase(DatabaseFile)
% Depuis la phase 2 de PLAN_REFONTE.md : enveloppe du module Modules.Quaternion (Valeurs/+Modules/Quaternion.m),
% pour un appel seul sur toute la base (fenêtre de commande, analyses) ; le
% pipeline appelle Modules.Quaternion.epaule par épaule (ComputeShoulderValues) puis
% Modules.Quaternion.cohorte. Lit cycles.mat quand il existe (ShoulderFiles).

fileList = ShoulderFiles(DatabaseFile);
if isempty(fileList)
    error('ComputeQuaternionCurvesFromDatabase:noDatabase', 'Base introuvable : %s - lancer la section 1 de MAIN_MULTI.m d''abord.', DatabaseFile);
end
P = [];
for iFile = 1:numel(fileList)
    disp(['Chargement : ', fileList{iFile}]);
    P = MergeParts(P, Modules.Quaternion.epaule(LoadShoulders(fileList{iFile})));
end
[Results, Curves] = Modules.Quaternion.cohorte(P);

end
