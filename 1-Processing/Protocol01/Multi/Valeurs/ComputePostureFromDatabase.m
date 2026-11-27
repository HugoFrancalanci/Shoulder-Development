% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   September 2026
% -------------------------------------------------------------------------
% Description:   Rapport postural (inclinaison thoracique + classification
%                de Moroder), calculé depuis PatientDatabase.mat plutôt
%                qu'en repassant par les C3D. Même patron que
%                Multi/Valeurs/ComputeClinicalContributionsFromDatabase.m.
%
%                Lit Trial(k).Joint(11).PostureSummary, déjà calculé
%                pendant le run C3D par Protocol01/Core/Thorax/
%                ComputeThoraxPosture.m (rien n'est recalculé ici) :
%                  thoracic_curvature_angle : angle 3D TV8->CV7 vs verticale,
%                      moyenne des 100 premières frames (0 deg = thorax
%                      vertical)
%                  SIR_R / SIR_L            : |ST DOF2 Y| (Joint 3 / 8),
%                      moyenne des 100 premières frames - approximation
%                      cinématique de la SIR de Moroder (CT), non validée
%                  moroder_R / moroder_L    : Type A (<=36) / B (<=46) / C
%                Les trajectoires marqueurs n'étant pas gardées dans la
%                base (FilterTrialForDatabase.m), toute autre définition de
%                l'inclinaison demande de relancer MAIN_MULTI.m.
%
%                Tâches : CALIBRATION3 (alias STATIC3 sur les sessions plus
%                anciennes, reporté sous 'CALIBRATION3'), ANALYTIC1,
%                ANALYTIC2 (la base garde aussi ANALYTIC3/4, non utilisées
%                ici).
%
%                Callable à tout moment depuis la fenêtre de commande :
%                  ComputePostureFromDatabase(DatabaseFile, OutputFile, ResultsFolder)
% -------------------------------------------------------------------------
% Inputs  : DatabaseFile  (char) chemin vers PatientDatabase.mat
%           OutputFile    (char) chemin de l'Excel de sortie
%           ResultsFolder (char, optionnel) dossier où se terminer (cd) une
%                         fois l'export fait ; omis = pas de cd
%           Opts          (struct, optionnel) AsymptomaticSelection (cell,
%                         {} par défaut) : épaules asymptomatiques {ID, côté,
%                         'PRE'/'POST', date} (voir userCommands_Multi.m),
%                         exportées dans une feuille séparée
% Outputs : Results (struct array) une ligne par patient/côté/tâche, PRE et
%           POST côte à côte - aussi retourné pour exploitation directe
%           AsymResults (struct array) une ligne par épaule asymptomatique/
%           tâche, pour la seule condition retenue
%           Fichier Excel écrit sur disque (feuilles 'Posture' et, si
%           AsymptomaticSelection non vide, 'Posture_Asymptomatic')
%           + 1 figure de distribution par tâche (PlotPostureDistribution :
%           inclinaison, SIR, % types d'inclinaison I-A/I-B/I-C (moyenne
%           ± 1 SD), % Moroder A/B/C - PRE vs
%           POST vs asymptomatique ; SIR > 100 deg = outlier exclu)
%           + corrélation inclinaison vs SIR par tâche/groupe
%           (CorrelatePosture : Pearson, Spearman, p, régression ; feuille
%           'Correlation_Incl_SIR' + 1 figure de nuages par tâche)
%           ThxFlex (struct array) flexion thoracique signée pendant le
%           geste, ANALYTIC1/2, PRE et POST, une ligne par patient/côté
%           (summariseThoraxFlexion, lecture seule des cycles de la base) ;
%           feuille 'Thorax_Flexion_Signed', colonnes au format de
%           Data_posture.xlsx (ex. analytic1_TXflex_Change_Post), puis
%           inclinaison latérale signée du thorax (DOF1 X, > 0 = du côté
%           opposé au bras mesuré), colonnes <tâche>_TXlat_<stat>_<Pre|Post>
%           (en scaption, le tronc compense surtout par l'inclinaison
%           latérale)
%           ThxFlexAsym (struct array) idem pour les épaules
%           asymptomatiques (cycles du bras asymptomatique, session
%           retenue seulement) ; feuille 'Thorax_Flexion_Signed_Asym',
%           colonnes <tâche>_TXflex_<stat>_Asym + Condition
% -------------------------------------------------------------------------
% Dependencies : None
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function [Results, AsymResults, ThxFlex, ThxFlexAsym] = ComputePostureFromDatabase(DatabaseFile, OutputFile, ResultsFolder, Opts)
% Depuis la phase 2 de PLAN_REFONTE.md : enveloppe du module Modules.Posture (Valeurs/+Modules/Posture.m),
% pour un appel seul sur toute la base (fenêtre de commande, analyses) ; le
% pipeline appelle Modules.Posture.epaule par épaule (ComputeShoulderValues) puis
% Modules.Posture.cohorte. Lit cycles.mat quand il existe (ShoulderFiles).
if nargin < 3, ResultsFolder = ''; end
if nargin < 4, Opts = struct(); end

fileList = ShoulderFiles(DatabaseFile);
if isempty(fileList)
    error('ComputePostureFromDatabase:noDatabase', 'Base introuvable : %s - lancer la section 1 de MAIN_MULTI.m d''abord.', DatabaseFile);
end
P = [];
for iFile = 1:numel(fileList)
    disp(['Chargement : ', fileList{iFile}]);
    P = MergeParts(P, Modules.Posture.epaule(LoadShoulders(fileList{iFile}), Opts));
end
[Results, AsymResults, ThxFlex, ThxFlexAsym] = Modules.Posture.cohorte(P, OutputFile, ResultsFolder, Opts);

end
