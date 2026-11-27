% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   September 2026
% -------------------------------------------------------------------------
% Description:   Rapport de contributions fonctionnelles huméro-
%                gravitationnelles (HG/GH/ST/TX), calculé depuis
%                PatientDatabase.mat plutôt qu'en repassant par les C3D.
%                Même patron que Multi/Valeurs/ComputeClinicalContributionsFromDatabase.m
%                (voir ce fichier comme référence) : décomposition Euler.
%                Seule différence : utilise HG (huméro-
%                gravitationnel, Joint 12/13 - orientation absolue de
%                l'humérus dans le référentiel patient-ICS/gravitationnel)
%                comme référence d'amplitude globale au lieu de HT (huméro-
%                thoracique, Joint 1/6).
%
%                DOF HG (Joint 12/13, séquence YXY) : contrairement à HT,
%                la séquence n'est PAS conditionnée par la sous-tâche (le
%                bloc ComputeKinematics.m ne teste que "contains(...,
%                'ANALYTIC')", pas ANALYTIC1 vs ANALYTIC2) - DOF1 X
%                (position 1) = élévation, pour ANALYTIC1 ET ANALYTIC2.
%                Donc pas de mapping DOF par tâche pour HG (contrairement à
%                HT). GH/ST/TX restent exactement les mêmes joints et les
%                mêmes DOF (task-dépendant pour GH, fixes pour ST/TX) que
%                dans ComputeClinicalContributionsFromDatabase.m - voir les
%                commentaires de la fonction locale ComputeFunctionalContributions
%                en bas de ce fichier pour le détail.
%
%                Fonction centralisée : la décomposition HG/GH/ST/TX
%                (ComputeFunctionalContributions) et le tracé des courbes
%                PRE/POST (PlotHGContributionsCurves) sont des fonctions
%                locales, en bas du fichier - même organisation que le
%                pendant HT.
%
%                Callable à tout moment depuis la fenêtre de commande
%                (ou un script), sans rien relancer sur les C3D :
%                  ComputeFunctionalContributionsFromDatabase(DatabaseFile, OutputFile, ResultsFolder)
%
%                Prérequis : avoir lancé MAIN_MULTI.m au moins
%                une fois avec SaveDatabase=true (voir userCommands_Multi.m)
%                pour générer PatientDatabase.mat.
% -------------------------------------------------------------------------
% Inputs  : DatabaseFile  (char) chemin vers PatientDatabase.mat
%           OutputFile    (char) chemin de l'Excel de sortie (contributions
%                         fonctionnelles)
%           ResultsFolder (char, optionnel) dossier où se terminer (cd) une
%                         fois l'export fait ; omis = pas de cd
%           Opts          (struct, optionnel) AsymptomaticSelection (cell, {} par défaut) :
%                         épaules asymptomatiques {ID, côté, 'PRE'/'POST',
%                         date} (voir userCommands_Multi.m), tracées en vert
%                         sur la figure des courbes et exportées dans la
%                         feuille 'Functional_Asymptomatic' (une ligne par
%                         épaule/tâche, colonnes <M>_ASYM_deg/_max_deg)
% Outputs : Results (struct array) une ligne par patient/côté/tâche - aussi
%           retourné pour exploitation directe sans repasser par l'Excel
%           AsymResults (struct array) épaules asymptomatiques
%           Curves (struct array, même indexation que Results) courbes
%           HG/GH/ST/TX_<PRE|POST> du cycle retenu (101 points), signées
%           dans la convention anatomique du côté droit (Orientation.m :
%           jamais repliées par abs ; HG élévation négative, ST rotation
%           latérale négative), pour ExportRegistre
%           AsymCurves (struct array, même indexation que AsymResults)
%           courbes HG/GH/ST/TX_ASYM des épaules asymptomatiques, avec
%           Numero et Condition (export vers le registre)
%           Fichier Excel écrit sur disque + une figure par tâche (courbes
%           PRE/POST)
% -------------------------------------------------------------------------
% Dependencies : None
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function [Results, AsymResults, Curves, AsymCurves] = ComputeFunctionalContributionsFromDatabase(DatabaseFile, OutputFile, ResultsFolder, Opts)
% Depuis la phase 2 de PLAN_REFONTE.md : enveloppe du module Modules.Fonctionnel (Valeurs/+Modules/Fonctionnel.m),
% pour un appel seul sur toute la base (fenêtre de commande, analyses) ; le
% pipeline appelle Modules.Fonctionnel.epaule par épaule (ComputeShoulderValues) puis
% Modules.Fonctionnel.cohorte. Lit cycles.mat quand il existe (ShoulderFiles).
if nargin < 3, ResultsFolder = ''; end
if nargin < 4, Opts = struct(); end

fileList = ShoulderFiles(DatabaseFile);
if isempty(fileList)
    error('ComputeFunctionalContributionsFromDatabase:noDatabase', 'Base introuvable : %s - lancer la section 1 de MAIN_MULTI.m d''abord.', DatabaseFile);
end
P = [];
for iFile = 1:numel(fileList)
    disp(['Chargement : ', fileList{iFile}]);
    P = MergeParts(P, Modules.Fonctionnel.epaule(LoadShoulders(fileList{iFile}), Opts));
end
[Results, AsymResults, Curves, AsymCurves] = Modules.Fonctionnel.cohorte(P, OutputFile, ResultsFolder, Opts);

end
