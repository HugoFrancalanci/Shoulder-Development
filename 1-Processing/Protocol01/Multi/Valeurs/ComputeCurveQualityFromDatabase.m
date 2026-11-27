% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   September 2026
% -------------------------------------------------------------------------
% Description:   Détection des courbes à forme aberrante par rapport à la
%                courbe moyenne, pour HT, HG, GH, ST, TX (thorax : une seule
%                ligne par patient ; seule l'inversion 'Inversee' y est
%                testée, pas la rugosité). La correction inversée est
%                appliquée à ST et TX uniquement dans les figures ; ANALYTIC1 et
%                ANALYTIC2 ; PRE et POST, depuis PatientDatabase.mat. Mêmes
%                joints/DOF que les sorties clinical/functional ; courbe
%                orientée dans le sens du mouvement (Orientation.oriente,
%                sans abs depuis le 26.11.2026) sur chaque cycle, puis
%                moyenne des cycles.
%                HT 1/6 DOF3|1, HG 12/13 DOF1, GH 2/7 DOF3|1, ST 3/8 DOF1
%                (DOF ANALYTIC1|ANALYTIC2).
%
%                Pour chaque groupe (tâche+métrique, PRE/POST/côtés
%                confondus), la courbe de référence est la moyenne des
%                courbes du groupe (recalculée sans les courbes aberrantes,
%                2 passes) et chaque courbe c est ajustée par c ~ a*t + b
%                (a >= 0 : une courbe inversée n'est pas acceptée) :
%                l'AMPLITUDE et l'OFFSET sont libres, seule la forme compte.
%
%                Deux scores LOCAUX (un RMSE global, lui, moyenne sur 101
%                points et noie un pic ou un saut de quelques points -
%                gardé en colonne informative seulement, RMSE_fit_deg) :
%                  MaxResid_deg  max |c - (a*t + b)| : plus grand écart
%                                ponctuel à la moyenne ajustée (pic, saut,
%                                repli en V, forme inversée)
%                  Rough_deg     max |dérivée seconde| de la courbe : détecte
%                                les discontinuités SANS référence
%                Chacun est converti en z-score robuste (médiane/MAD) de
%                son log dans le groupe : RobustZ_MaxResid, RobustZ_Rough.
%                Le seuil est relatif à la distribution du groupe, pas un
%                nombre de degrés fixé (voir plus bas quels scores comptent
%                pour le verdict).
%                Corr_vsMean : corrélation de Pearson SIGNEE avec la référence.
%                Négative = la courbe va à l'opposé de la moyenne (cloche
%                inversée ou en U, typiquement une courbe brute qui traverse
%                zéro à cause d'un offset et que abs() replie) : Reason
%                'Inversee' si Corr_vsMean < CorrThresh (défaut 0). Ces
%                courbes lisses n'ont ni pic ni saut, donc les scores locaux
%                ne les voient pas ; elles sont aussi exclues de la
%                référence pour ne pas la tirer.
%                CRITERES D'EXCLUSION (verdict) : forte discontinuité
%                (RobustZ_Rough > ZThresh -> Reason 'Rough') et inversion vs
%                moyenne (Corr_vsMean < CorrThresh -> 'Inversee'), seuls ou
%                combinés ('Rough+Inversee'), sinon 'OK'. MaxResid_deg et
%                RobustZ_MaxResid restent en colonnes INFORMATIVES (trop
%                d'outliers), n'entrent ni dans le verdict ni dans la
%                référence. RobustZ = RobustZ_Rough.
%                Colonnes de diagnostic sur le brut signé : Range_raw_deg
%                (max-min du brut, indépendant du signe et de l'offset),
%                CrossesZero (le brut traverse zéro, ce que abs() replie),
%                Raw_ExcSign (sens de l'excursion brute par rapport au repos).
%
%                ZThresh est provisoire (défaut 3) : régler d'après les
%                courbes superposées et la figure interactive.
%
% Inputs  : DatabaseFile  (char) chemin vers PatientDatabase.mat
%           OutputFile    (char) chemin de l'Excel de sortie (feuilles
%                         Curve_Quality et Summary)
%           ResultsFolder (char, optionnel) dossier où se terminer (cd)
%           Opts          (struct, optionnel) champs : ZThresh (3),
%                         CorrThresh (0), AsymptomaticSelection ({} par
%                         défaut ; épaules asymptomatiques {ID, côté,
%                         'PRE'/'POST', date}, voir userCommands_Multi.m) :
%                         scorées À PART (référence = moyenne des
%                         asymptomatiques seules, patients inchangés),
%                         feuilles 'Curve_Quality_Asymptomatic' et
%                         'Summary_Asymptomatic' ; pas sur les figures
% Outputs : Results (struct array) une ligne par courbe
%           Excel + 1 figure de courbes superposées par tâche (OK gris,
%           aberrante rouge, moyenne noire) + la même en courbes BRUTES
%           signées (sans abs, ligne 0) + la même figure abs avec la
%           correction inversée (courbes inversées corrigées en vert, ST et
%           TX seulement) + 1 figure
%           interactive :
%           ANALYTIC2, un patient à la fois, tous les DOF (HT, HG, GH,
%           ST) ; touche 'a' = patient suivant, 'q' = précédent (cliquer
%           d'abord sur la figure pour lui donner le focus clavier) + sa
%           figure "Diagnostic patient".
% -------------------------------------------------------------------------
% Dependencies : None
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function [Results, AsymResults] = ComputeCurveQualityFromDatabase(DatabaseFile, OutputFile, ResultsFolder, Opts)
% Depuis la phase 2 de PLAN_REFONTE.md : enveloppe du module Modules.QualiteCourbes (Valeurs/+Modules/QualiteCourbes.m),
% pour un appel seul sur toute la base (fenêtre de commande, analyses) ; le
% pipeline appelle Modules.QualiteCourbes.epaule par épaule (ComputeShoulderValues) puis
% Modules.QualiteCourbes.cohorte. Lit cycles.mat quand il existe (ShoulderFiles).
if nargin < 3, ResultsFolder = ''; end
if nargin < 4, Opts = struct(); end

fileList = ShoulderFiles(DatabaseFile);
if isempty(fileList)
    error('ComputeCurveQualityFromDatabase:noDatabase', 'Base introuvable : %s - lancer la section 1 de MAIN_MULTI.m d''abord.', DatabaseFile);
end
P = [];
for iFile = 1:numel(fileList)
    disp(['Chargement : ', fileList{iFile}]);
    P = MergeParts(P, Modules.QualiteCourbes.epaule(LoadShoulders(fileList{iFile}), Opts));
end
[Results, AsymResults] = Modules.QualiteCourbes.cohorte(P, OutputFile, ResultsFolder, Opts);

end
