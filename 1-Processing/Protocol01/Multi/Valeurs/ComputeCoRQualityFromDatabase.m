% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   September 2026
% -------------------------------------------------------------------------
% Description:   Rapport de qualité de la reconstruction du centre de
%                rotation (CoR) glénohuméral (SCoRE, Ehrig et al. 2006),
%                calculé depuis PatientDatabase.mat plutôt qu'en repassant
%                par les C3D. Même patron que Multi/Core/
%                ComputeClinicalContributionsFromDatabase.m.
%
%                IMPORTANT - contrairement aux rapports HT/HG : la
%                calibration SCoRE est faite UNE SEULE FOIS par
%                patient/côté/condition (PRE ou POST), en poolant un jeu
%                fixe d'essais de calibration (ANALYTIC2, ANALYTIC4,
%                FUNCTIONAL1, FUNCTIONAL3 par défaut - voir Core/CoR/
%                ComputeSCoRE.m), PAS par tâche ANALYTIC1/ANALYTIC2. Le CoR
%                ainsi calibré est ensuite réutilisé pour reconstruire tous
%                les essais de la session, ANALYTIC1 inclus. Donc une seule
%                valeur de qualité par patient/côté/condition ici, pas une
%                par tâche.
%
%                Stockage dans la base : Session.SCoRE (calculé dans
%                Core/CoR/ComputeSCoRE.m) est sauvegardé tel quel dans
%                Database(i).PRE.Session / Database(i).POST.Session (voir
%                MAIN_MULTI.m, BatchDatabase(k).(condition).Session
%                = Session). Champs utilisés ici :
%                  Session.SCoRE.R/.L.residual_mm        [1xN] mm - agrément
%                    CoR estimé via Ti vs via Tj, par frame de calibration
%                    pooled (N = nb de frames valides pooled ; quality metric)
%                  Session.SCoRE.R/.L.clusterRMS.scapula_mm / .humerus_mm
%                    scalaire, mm - RMS du fit rigide (Soder) du cluster
%
%                Pas de seuil "officiel" validé dans le code pour flaguer un
%                résidu comme mauvais (ComputeCTGoldStandardCoR.m /
%                ExploreSCoRECombos.m mesurent une distance à un CT gold
%                standard, ~20-28mm, ce qui n'est PAS la même métrique que
%                ce résidu d'auto-cohérence Ti/Tj). Le seuil ThresholdMM ici
%                est donc un paramètre ajustable (défaut 30mm) - regarder la
%                distribution sur le graphe produit avant de se fier au
%                flag Excel.
%
%                Callable à tout moment depuis la fenêtre de commande
%                (ou un script), sans rien relancer sur les C3D :
%                  ComputeCoRQualityFromDatabase(DatabaseFile, OutputFile, ResultsFolder)
%                  ComputeCoRQualityFromDatabase(DatabaseFile, OutputFile, ResultsFolder, ThresholdMM)
%
%                Prérequis : avoir lancé MAIN_MULTI.m au moins
%                une fois avec SaveDatabase=true (voir userCommands_Multi.m)
%                pour générer PatientDatabase.mat.
% -------------------------------------------------------------------------
% Inputs  : DatabaseFile  (char) chemin vers PatientDatabase.mat
%           OutputFile    (char) chemin de l'Excel de sortie (qualité CoR)
%           ResultsFolder (char, optionnel) dossier où se terminer (cd) une
%                         fois l'export fait ; omis = pas de cd
%           ThresholdMM   (double, optionnel) seuil de résidu moyen (mm) au-
%                         delà duquel une ligne est flaguée 'A verifier'
%                         dans Flag_PRE/Flag_POST. Défaut 15.
%           Opts          (struct, optionnel) AsymptomaticSelection (cell,
%                         {} par défaut) : épaules asymptomatiques {ID, côté,
%                         'PRE'/'POST', date} (voir userCommands_Multi.m),
%                         exportées dans la feuille 'CoR_Asymptomatic' (une
%                         ligne par épaule, condition retenue seulement ; pas
%                         sur la figure)
% Outputs : Results (struct array) une ligne par patient/côté - aussi
%           retourné pour exploitation directe sans repasser par l'Excel
%           AsymResults (struct array) une ligne par épaule asymptomatique
%           Fichier Excel écrit sur disque + 1 figure diagnostique (résidu
%           SCoRE trié, PRE vs POST, patients au-dessus du seuil étiquetés)
% -------------------------------------------------------------------------
% Dependencies : None
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function [Results, AsymResults] = ComputeCoRQualityFromDatabase(DatabaseFile, OutputFile, ResultsFolder, ThresholdMM, Opts)
% Depuis la phase 2 de PLAN_REFONTE.md : enveloppe du module Modules.QualiteCoR (Valeurs/+Modules/QualiteCoR.m),
% pour un appel seul sur toute la base (fenêtre de commande, analyses) ; le
% pipeline appelle Modules.QualiteCoR.epaule par épaule (ComputeShoulderValues) puis
% Modules.QualiteCoR.cohorte. Lit cycles.mat quand il existe (ShoulderFiles).
if nargin < 3, ResultsFolder = ''; end
if nargin < 4 || isempty(ThresholdMM), ThresholdMM = 30; end
if nargin < 5, Opts = struct(); end

fileList = ShoulderFiles(DatabaseFile);
if isempty(fileList)
    error('ComputeCoRQualityFromDatabase:noDatabase', 'Base introuvable : %s - lancer la section 1 de MAIN_MULTI.m d''abord.', DatabaseFile);
end
P = [];
for iFile = 1:numel(fileList)
    disp(['Chargement : ', fileList{iFile}]);
    P = MergeParts(P, Modules.QualiteCoR.epaule(LoadShoulders(fileList{iFile}), ThresholdMM, Opts));
end
[Results, AsymResults] = Modules.QualiteCoR.cohorte(P, OutputFile, ResultsFolder, ThresholdMM, Opts);

end
