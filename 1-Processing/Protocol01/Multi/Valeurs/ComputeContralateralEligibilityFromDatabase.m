% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
%                https://www.unige.ch/medecine/chiru/en/research-groups/nicolas-holzer-et-florent-moissenet
% License    :   Creative Commons Attribution-NonCommercial 4.0 International License
%                https://creativecommons.org/licenses/by-nc/4.0/legalcode
% Source code:   To be defined
% Reference  :   To be defined
% Date       :   August 2026
% -------------------------------------------------------------------------
% Description:   Screens the CONTRALATERAL shoulder (opposite to the side
%                analysed/operated - Database(i).Side, from PatientSelection
%                in userCommands_Multi.m) of every patient in
%                PatientDatabase.mat against 3 eligibility criteria for use
%                as an "asymptomatic" reference shoulder in the cohort, on
%                TWO independent range-of-motion measures - humero-thoracic
%                (HT) and humero-gravitational (HG) - each producing its
%                own overall verdict (Eligible_Overall_HT/_HG):
%
%                1a) HT_Criterion: humero-thoracic ANALYTIC1 (flexion-type,
%                   dof3) OR ANALYTIC2 (abduction-type, dof1) exceeds an
%                   AGE- AND SEX-SPECIFIC normative mean (not a fixed 120°
%                   for everyone) - see normativeMean, local function,
%                   sourced from Gill et al. 2020 (BMC Musculoskeletal
%                   Disorders 21:676, "Shoulder range of movement in the
%                   general population: age and gender stratified
%                   normative data using a community-based cohort") Tables
%                   1 (flexion) and 2 (abduction), mean active ROM by
%                   5-year age group/sex/side, n=2404 community-based
%                   cohort WITHOUT shoulder pain/stiffness history. Euler-
%                   based (Joint(1) right / Joint(6) left, same joints/
%                   convention as ComputeClinicalContributionsFromDatabase.m's
%                   HT). The Euler DOF that carries flexion/extension is
%                   task-dependent (Protocol01/Core/ComputeKinematics.m,
%                   ISB comment blocks) - NOT the same DOF index as
%                   ComputeClinicalContributions' ANALYTIC2 (dofHT=1, X):
%                     ANALYTIC1 (sequence ZXY) : DOF index 3 (Z) = flexion/extension
%                     ANALYTIC2 (sequence XZY) : DOF index 1 (X) = elevation/abduction
%                   (same indices for Joint 1 and Joint 6 - only the sign
%                   is flipped on the left side for ISB symmetry, which
%                   does not affect a max-min range).
%                1b) HG_Criterion: humero-gravitational range of motion
%                   (humerus relative to the fixed vertical/gravity frame,
%                   not the - possibly leaning - trunk), same age/sex-
%                   normative comparison as HT (see 1a) - methodologically
%                   this is actually the better match: Gill et al.'s
%                   inclinometer is gravity-referenced (patient standing),
%                   i.e. it measures the same thing HG does, whereas HT is
%                   trunk-relative. Unlike HT, the elevation DOF is DOF1 for BOTH
%                   tasks (no task-dependent switching) and is stored
%                   identically on both sides (no sign flip on DOF1,
%                   confirmed in ComputeKinematics.m - only DOF2/DOF3 get
%                   sign-flipped on the left).
%                   Both HT_Criterion and HG_Criterion combine flexion vs
%                   abduction via OR (either exceeding ITS OWN age/sex
%                   norm is enough - see romCriterionOrDualThreshold),
%                   matching the same "ANALYTIC1 OR ANALYTIC2" spirit the
%                   fixed-threshold version had. HT_NormFlexion_deg/
%                   HT_NormAbduction_deg (and the HG_ equivalents) report
%                   the exact normative value used for that patient, for
%                   auditability. Blank ('') if age or sex is unknown, or
%                   age < 20 (article only covers 20+) - NOT silently
%                   defaulted to Non.
%                2) HT_EVA_Criterion/HG_EVA_Criterion: mean pain score
%                   (Session.Pain) across the 4 ANALYTIC tasks, taken
%                   directly for the CONTRALATERAL side (unlike
%                   ComputePatientInfos.m's EVA_PRE/POST, which targets the
%                   affected side with a fallback - here the side is fixed
%                   to the contralateral one, no fallback) < 1 (changed from
%                   ==0, 2026-08-26). ONE PER
%                   BUNDLE (not shared) - see the PRE/POST rule below for
%                   why: HT's EVA must come from the SAME condition as
%                   HT's ROM, and likewise for HG, so they can genuinely
%                   differ between the two bundles.
%                3) Antecedents_Criterion: none of Pathology.Diagnosis.d1-d5,
%                   Pathology.PlanedSurgery.i1-i5, Pathology.PreviousSurgery.i1-i5
%                   mention the contralateral side in their free text.
%                   Confirmed on real data that the side is always spelled
%                   out there (e.g. Barbaglia_Nury_739322: analysed side
%                   Gauche, but PreviousSurgery lists "Arthoplastie totale
%                   inversee d'epaule (droite, 2017)" - a prior RTSA on the
%                   CONTRALATERAL side) - detected with a "droit"/"gauche"
%                   keyword search (case-insensitive substring, matches
%                   both "droit"/"droite" and "gauche"), plus a "bilat"
%                   keyword search on the SAME entries (e.g. "Luxation
%                   bilaterale" - real case, Gokay_Bora_97867893 - names no
%                   side explicitly but clearly involves both). Pathology.
%                   Diagnosis.side itself is also checked for a bilateral
%                   marker ("D&G"/"bilat..."). Shared by both verdicts.
%
%                ONE ROW PER PATIENT. PRE/POST combination rule, decided
%                per BUNDLE (HT-bundle = HT_Criterion+HT_EVA_Criterion+
%                Antecedents_Criterion; HG-bundle = the HG equivalent) -
%                NOT per individual criterion (that was a bug in an
%                earlier version of this logic: it let e.g. HT_Criterion
%                come from PRE while the EVA feeding into Eligible_Overall_HT
%                came from POST - two different real-world timepoints
%                mixed into one verdict, which doesn't correspond to any
%                actual clinical visit of that patient). Within a bundle,
%                it's ALWAYS "all 3 from PRE" or "all 3 from POST", never a
%                mix - see bundleStopAtPre, local function:
%                  1) Evaluate ROM + EVA at PRE. If that alone already
%                     gives Eligible_Overall_*='Oui' (with Antecedents,
%                     which doesn't vary by condition - see below) -> use
%                     PRE for BOTH ROM and EVA in this bundle, done.
%                  2) Otherwise -> evaluate ROM + EVA at POST instead; if
%                     POST has ANY usable data (Trial or Session present),
%                     use POST for BOTH ROM and EVA in this bundle,
%                     whatever verdict that gives (Oui/Non/blank).
%                  3) POST has no data either -> fall back to PRE's (non-
%                     passing) ROM+EVA pair - i.e. PRE and POST both
%                     fail/missing -> Non (or blank if truly nothing at all).
%                `HT_Condition`/`HG_Condition` record which condition
%                determined that ENTIRE bundle (ROM and EVA together) -
%                HT and HG remain two INDEPENDENT reports and MAY still
%                resolve to a DIFFERENT condition from EACH OTHER (e.g.
%                HT_Condition='PRE' while HG_Condition='POST', if HT
%                already passed as a whole at PRE but HG only passed as a
%                whole at POST) - only the mix WITHIN one bundle is excluded.
%
%                Antecedents are the one exception - a medical-history
%                fact, not a session measurement - so they stay a UNION of
%                BOTH PRE and POST text (POST being a superset of PRE in
%                practice - new lines are only appended at POST, see
%                Antich_Jaime_617113/Abreu_Serafim_301190 in the raw data),
%                computed once per patient, not tied to whichever condition
%                HT/HG/EVA happened to settle on.
%
%                Patients whose PatientSelection side is "RL" (both sides
%                analysed) have no contralateral side: all criteria and
%                both Eligible_Overall_HT/_HG left blank, ContralateralSide
%                = 'N/A (deux cotes analyses)'.
%
%                A criterion left blank ('') means the underlying data is
%                missing (not "non") - the corresponding Eligible_Overall_*
%                is then also left blank rather than defaulting to Non, so
%                missing-data rows are distinguishable from genuine
%                failures at a glance.
%
%                Antecedents_Details lists which field(s) triggered
%                Antecedents_Criterion='Non', so a manual double-check
%                stays easy (free-text medical fields, keyword search only).
%
%                HT_Max_deg/HG_Max_deg = max(*_ANALYTIC1_deg, *_ANALYTIC2_deg)
%                FOR WHICHEVER CONDITION WON (see HT_Condition/HG_Condition) -
%                the same value HT_Criterion/HG_Criterion is based on.
%                (The HT_130/140/150/160 fixed-threshold stratification
%                columns from an earlier version were removed 2026-08-26,
%                once Eligible_Overall_HT/_HG became age/sex-normative -
%                a flat 130/140/150/160° bar no longer meant anything
%                consistent once the real pass/fail bar moved per patient.)
%
%                Age/Gender: one pair per patient (not per bundle), simple
%                PRE-priority/POST-fallback reporting fields (see
%                getPatientAgeGender) - independent of which condition
%                HT/HG individually settled on, just here so the cohort's
%                age/sex spread is visible next to the eligibility result.
%                Gender: 1=Femme, 0=Homme, blank=inconnu (ComputePatientInfos.m
%                convention).
%
%                HT_FailureReason/HG_FailureReason: which of the 3 criteria
%                explicitly failed ('Non'), joined (e.g. "ROM + EVA") - only
%                populated when the overall verdict is a CONFIRMED 'Non'
%                (blank if 'Oui' or '' - a missing-data row has nothing
%                confirmed to attribute a failure to).
%
%                Six figures generated after the Excel export, three per
%                measure (HT then HG): (1) PlotContralateralROM, local
%                function - histogram of *_Max_deg across ALL contralateral
%                shoulders with a valid measurement (not just the eligible
%                ones), to see the full distribution shape; (2)
%                PlotEligibilityCounts, local function - bar chart of the
%                REAL outcome, counts of Eligible_Overall_HT/_HG =
%                Oui/Non/blank - this is what replaced the old fixed-
%                threshold stratification bars, which stopped reflecting
%                the actual (now per-patient) criterion; (3)
%                PlotFailureBreakdown, local function - among the 'Non'
%                patients, how many have EACH of ROM/EVA/Antécédents among
%                their failure reasons (not mutually exclusive - a patient
%                failing two criteria counts in both bars), to see which
%                criterion is the biggest blocker overall.
%
%                Callable at any time from the command window, once
%                PatientDatabase.mat exists (SaveDatabase=true) - same usage
%                as ComputeClinicalContributionsFromDatabase.m:
%                  ComputeContralateralEligibilityFromDatabase(DatabaseFile, OutputFile, ResultsFolder)
% -------------------------------------------------------------------------
% Inputs  : DatabaseFile  (char) path to PatientDatabase.mat (or its
%                         _partXofY.mat siblings, see NumDatabaseParts)
%           OutputFile    (char) output Excel path
%           ResultsFolder (char, optional) folder to cd() into once done;
%                         omitted = no cd
% Outputs : Results (struct array), one row per patient - also returned for
%           direct use without going through the Excel. Excel file written
%           to disk.
% -------------------------------------------------------------------------
% Dependencies : None
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function Results = ComputeContralateralEligibilityFromDatabase(DatabaseFile, OutputFile, ResultsFolder)
% Depuis la phase 2 de PLAN_REFONTE.md : enveloppe du module Modules.Eligibilite (Valeurs/+Modules/Eligibilite.m),
% pour un appel seul sur toute la base (fenêtre de commande, analyses) ; le
% pipeline appelle Modules.Eligibilite.epaule par épaule (ComputeShoulderValues) puis
% Modules.Eligibilite.cohorte. Lit cycles.mat quand il existe (ShoulderFiles).
if nargin < 3, ResultsFolder = ''; end

fileList = ShoulderFiles(DatabaseFile);
if isempty(fileList)
    error('ComputeContralateralEligibilityFromDatabase:noDatabase', 'Base introuvable : %s - lancer la section 1 de MAIN_MULTI.m d''abord.', DatabaseFile);
end
P = [];
for iFile = 1:numel(fileList)
    disp(['Chargement : ', fileList{iFile}]);
    P = MergeParts(P, Modules.Eligibilite.epaule(LoadShoulders(fileList{iFile})));
end
Results = Modules.Eligibilite.cohorte(P, OutputFile, ResultsFolder);

end
