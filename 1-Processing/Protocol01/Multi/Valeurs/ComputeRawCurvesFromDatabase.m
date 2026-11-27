% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Données brutes pour le registre (Registre_Epaule) : les
%                trois angles d'Euler (X, Y, Z) de chaque articulation, sur
%                le cycle retenu de chaque tâche, depuis PatientDatabase.mat.
%                Articulations : HT (Joint 1 / 6), GH (Joint 2 / 7),
%                ST (Joint 3 / 8) du côté de l'épaule, et thorax (Joint 11,
%                articulation partagée, repli sur l'autre champ de cycles
%                comme BestCycle.raw).
%                Angles SIGNÉS (pas d'abs, contrairement aux décompositions
%                Clinique et Fonctionnel), rangés comme dans
%                Protocol01/Core/ComputeKinematics.m : position 1 = X,
%                2 = Y, 3 = Z, quelle que soit la séquence. Séquences :
%                HT et GH ZXY (ANALYTIC1), XZY (ANALYTIC2), YXZ (ANALYTIC3/4) ;
%                ST YXZ et thorax ZXY pour toutes les tâches.
%                Cycle retenu : BestCycle.select (le même que les
%                décompositions Clinique et Fonctionnel), 101 points ;
%                moyenne des cycles si aucun cycle n'est retenu.
%                Pas de correction des courbes inversées (données brutes).
%
%                Callable à tout moment depuis la fenêtre de commande :
%                  RawCurves = ComputeRawCurvesFromDatabase(DatabaseFile)
%                puis RegCourbes.Brut = RawCurves avant ExportRegistre
%                (section « Registre » de MAIN_MULTI.m).
% -------------------------------------------------------------------------
% Inputs  : DatabaseFile (char) chemin vers PatientDatabase.mat (ou ses
%                        parties _partXofY, détectées automatiquement)
% Outputs : Curves (struct array) une ligne par épaule et par tâche :
%           Numero, PatientID, Side, Task et les champs <ART><AXE>_<PRE|POST>
%           de 101 points (ART = HT, GH, ST, TX ; AXE = X, Y, Z), lus par
%           ExportRegistre.m (articulation « HTX », « GHY »...)
% -------------------------------------------------------------------------
% Dependencies : BestCycle.m
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function Curves = ComputeRawCurvesFromDatabase(DatabaseFile)
% Depuis la phase 2 de PLAN_REFONTE.md : enveloppe du module Modules.Brut (Valeurs/+Modules/Brut.m),
% pour un appel seul sur toute la base (fenêtre de commande, analyses) ; le
% pipeline appelle Modules.Brut.epaule par épaule (ComputeShoulderValues) puis
% Modules.Brut.cohorte. Lit cycles.mat quand il existe (ShoulderFiles).

fileList = ShoulderFiles(DatabaseFile);
if isempty(fileList)
    error('ComputeRawCurvesFromDatabase:noDatabase', 'Base introuvable : %s - lancer la section 1 de MAIN_MULTI.m d''abord.', DatabaseFile);
end
P = [];
for iFile = 1:numel(fileList)
    disp(['Chargement : ', fileList{iFile}]);
    P = MergeParts(P, Modules.Brut.epaule(LoadShoulders(fileList{iFile})));
end
Curves = Modules.Brut.cohorte(P);

end
