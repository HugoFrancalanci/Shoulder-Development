% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   August 2026
% -------------------------------------------------------------------------
% Description:   Rapport de contributions cliniques humérothoraciques
%                (HT/GH/ST/TX), calculé depuis PatientDatabase.mat plutôt
%                qu'en repassant par les C3D. Remplace le calcul qui vivait
%                auparavant dans MAIN_MULTI.m (retiré de là -
%                voir son en-tête).
%                Fonction centralisée : la décomposition HT/GH/ST/TX
%                (anciennement Multi/Core/ComputeHTContributions.m,
%                renommée ComputeClinicalContributions) et le
%                tracé des courbes PRE/POST (anciennement
%                Multi/Plot/PlotHTContributionsCurves.m) sont fusionnés ici
%                comme fonctions locales, en bas du fichier - inchangées,
%                pas de fichiers séparés.
%
%                Callable à tout moment depuis la fenêtre de commande
%                (ou un script), sans rien relancer sur les C3D :
%                  ComputeClinicalContributionsFromDatabase(DatabaseFile, OutputFile, ResultsFolder)
%
%                Prérequis : avoir lancé MAIN_MULTI.m au moins
%                une fois avec SaveDatabase=true (voir userCommands_Multi.m)
%                pour générer PatientDatabase.mat.
%
%                Comme Trial est déjà entièrement calculé (Segment/Joint/
%                Euler/cycles), cette fonction tourne en quelques secondes
%                sur toute la cohorte, même à 182 patients - contrairement
%                à MAIN_MULTI.m qui doit relire chaque C3D.
%
%                Pour ajouter une AUTRE analyse depuis le .mat (posture,
%                Moroder...) : même patron - un fichier .m séparé dans
%                Multi/Core/, avec sa propre fonction ComputeXxx(Trial)
%                (locale ou non), appelée pour Database(i).PRE.Trial et
%                Database(i).POST.Trial.
% -------------------------------------------------------------------------
% Inputs  : DatabaseFile  (char) chemin vers PatientDatabase.mat
%           OutputFile    (char) chemin de l'Excel de sortie (contributions
%                         cliniques)
%           ResultsFolder (char, optionnel) dossier où se terminer (cd) une
%                         fois l'export fait ; omis = pas de cd
%           Opts          (struct, optionnel) AsymptomaticSelection (cell, {} par défaut) :
%                         épaules asymptomatiques {ID, côté, 'PRE'/'POST',
%                         date} (voir userCommands_Multi.m), tracées en vert
%                         sur la figure des courbes et exportées dans la
%                         feuille 'Clinical_Asymptomatic' (une ligne par
%                         épaule/tâche, colonnes <M>_ASYM_deg/_max_deg),
%                         Export (true : écrit OutputFile), Plot (true :
%                         figure des courbes) ; Export = Plot = false pour
%                         ne récupérer que les sorties (ExportSHRCurvesFromDatabase)
% Outputs : Results (struct array) une ligne par patient/côté - aussi
%           retourné pour exploitation directe sans repasser par l'Excel
%           AsymResults (struct array) épaules asymptomatiques
%           Curves (struct array, même indexation que Results) courbes
%           HT/GH/ST/TX_<PRE|POST> du cycle retenu (101 points), signées
%           dans la convention anatomique du côté droit (Orientation.m :
%           jamais repliées par abs ; ST rotation latérale négative)
%           AsymCurves (struct array, même indexation que AsymResults)
%           courbes HT/GH/ST/TX_ASYM des épaules asymptomatiques, avec
%           Numero et Condition (export vers le registre)
%           Fichier Excel écrit sur disque + figure des courbes PRE/POST
% -------------------------------------------------------------------------
% Dependencies : None
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function [Results, AsymResults, Curves, AsymCurves] = ComputeClinicalContributionsFromDatabase(DatabaseFile, OutputFile, ResultsFolder, Opts)
% Depuis la phase 2 de PLAN_REFONTE.md : enveloppe du module Modules.Clinique (Valeurs/+Modules/Clinique.m),
% pour un appel seul sur toute la base (fenêtre de commande, analyses) ; le
% pipeline appelle Modules.Clinique.epaule par épaule (ComputeShoulderValues) puis
% Modules.Clinique.cohorte. Lit cycles.mat quand il existe (ShoulderFiles).
if nargin < 3, ResultsFolder = ''; end
if nargin < 4, Opts = struct(); end

fileList = ShoulderFiles(DatabaseFile);
if isempty(fileList)
    error('ComputeClinicalContributionsFromDatabase:noDatabase', 'Base introuvable : %s - lancer la section 1 de MAIN_MULTI.m d''abord.', DatabaseFile);
end
P = [];
for iFile = 1:numel(fileList)
    disp(['Chargement : ', fileList{iFile}]);
    P = MergeParts(P, Modules.Clinique.epaule(LoadShoulders(fileList{iFile}), Opts));
end
[Results, AsymResults, Curves, AsymCurves] = Modules.Clinique.cohorte(P, OutputFile, ResultsFolder, Opts);

end
