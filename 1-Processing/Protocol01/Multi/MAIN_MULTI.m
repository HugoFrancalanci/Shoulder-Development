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
% Description:   Pipeline multi-patients en trois étapes, une section chacune
%                (arborescence et suite de la refonte : PLAN_REFONTE.md) :
%                  1. Traitement (Traitement\) : épaules de PatientSelection
%                     (userCommands_Multi.m ou registre), par paquets de
%                     BatchSize épaules traitées en parallèle (parfor, une
%                     épaule par worker) ; runProtocol01() pour chaque séance
%                     PRE/POST, un .mat par épaule (Trial sans .btk +
%                     Patient/Session/Pathology), PatientInfos et
%                     DataAvailability en Excel.
%                  2. Valeurs (Valeurs\) : chaque cycles.mat lu une fois,
%                     modules par épaule (Valeurs\+Modules, ComputeShoulderValues)
%                     en parallèle, puis sorties de la cohorte (Excel, figures).
%                Recalcul sur changement (phase 4) : etat.json de chaque épaule
%                (Registre\ShoulderState.m, Registre\CodeVersion.m) ; seules les
%                épaules dont les sources ou le code ont changé sont refaites,
%                annoncées avant de commencer ; RecomputeAll = true refait tout.
%                  3. Registre (Registre\) : resultats.csv, courbes.csv,
%                     controles.csv (disponibilité), run.json, puis
%                     notification du site, seul chemin vers le registre.
%                Les analyses d'articles sont hors du pipeline, dans
%                Analyses\ (MAIN_E02_01.m, MAIN_TPC2.m).
%
%                Chaque .mat est écrit en une seule fois (save() en bloc,
%                -nocompression) une fois son paquet traité : les écritures
%                partielles dans un struct array imbriqué stocké en
%                -v7.3/HDF5 ont un coût fixe élevé par appel (mesuré ~25x
%                plus lent), indépendant du volume réel écrit.
% -------------------------------------------------------------------------

%% 1. Traitement : séances de chaque épaule -> un .mat par épaule
% runProtocol01 par séance (PRE, POST), parfor par paquets de BatchSize
% épaules, .mat dans ProjectFolder\Patients\<n°>_<ID>_<côté>\, puis
% PatientInfos_Summary.xlsx et DataAvailability_Summary.xlsx
clearvars; close all; warning off; clc;
disp('Pipeline multi-patients');
ticTotal = tic;

% -------------------------------------------------------------------------
% CONFIGURATION
% -------------------------------------------------------------------------
Folder.toolbox = resolveToolboxFolder();
Folder.deps    = fullfile(fileparts(Folder.toolbox), 'dependencies');
addMultiPaths(Folder.toolbox);

run(fullfile(Folder.toolbox, 'Multi', 'userCommands_Multi.m'));

if isempty(DataFolder)
    DataFolder = uigetdir('', 'Sélectionner le dossier Data');
    if isequal(DataFolder, 0), disp('Annulé.'); return; end
end

% Raccourcit DataFolder via un lecteur virtuel (subst)
shortDrive = 'S:';
isCD8 = strcmp(getenv('COMPUTERNAME'), 'CD-8K18T74');
if isCD8
    % S: déjà pris sur ce PC :
    % première lettre libre à partir de Z:
    shortDrive = findFreeDriveLetter();
end
longDataFolder = DataFolder;
DataFolder = EnsureShortDataPath(DataFolder, shortDrive);
if isCD8 && strcmp(DataFolder, longDataFolder)
    error('MAIN_MULTI:substFailed', ...
        'subst %s a échoué (voir warning ci-dessus) - arrêt avant traitement, les C3D ne seraient pas lisibles (chemins > 260 caractères).', ...
        shortDrive);
end

% Transmis à runProtocol01 via Folder
Folder.skipKinematics = SkipKinematics;

% Séances pas encore traitées par l'opérateur (09.12.2026) : une épaule n'entre
% dans le run que si ses séances PRE et POST ont leur .mat des bornes des
% cycles (dossier de la séance, écrit en dernier, après les C3D de Processed\).
% Sinon elle attend le prochain run, retirée de tout le calcul (pas de valeurs
% partielles). Numéros du registre gardés.
if ~exist('PatientNumbers', 'var') || numel(PatientNumbers) ~= size(PatientSelection, 1)
    PatientNumbers = (1:size(PatientSelection, 1))';
end
SelectionComplete = PatientSelection; NumerosComplets = PatientNumbers;   % pour l'export de fin de section
[enAttente, seancesManquantes] = seancesNonTraitees(DataFolder, PatientSelection);
if any(enAttente)
    k = find(enAttente);
    fprintf('En attente, retirées du run (séance sans .mat des bornes des cycles) : %s\n', strjoin(arrayfun(@(i) ...
        sprintf('n°%d (%s)', PatientNumbers(i), seancesManquantes{i}), k(:)', 'UniformOutput', false), ', '));
    PatientSelection = PatientSelection(~enAttente, :);
    PatientNumbers   = PatientNumbers(~enAttente);
end

disp(['Patients à traiter : ', num2str(size(PatientSelection, 1))]);

% -------------------------------------------------------------------------
% BOUCLE PATIENTS / SESSIONS
% -------------------------------------------------------------------------
% Infos démographiques/cliniques
nPatientRows = size(PatientSelection, 1);
% Numéro du registre de chaque ligne (userCommands_Multi.m) ; à défaut, le
% numéro de ligne (cohorte complète dans l'ordre des numéros)
if ~exist('PatientNumbers', 'var') || numel(PatientNumbers) ~= nPatientRows
    PatientNumbers = (1:nPatientRows)';
end
PatientInfos = newPatientInfosStruct(nPatientRows);

ErrorLogPerPatient  = cell(nPatientRows, 1);
DataAvailPerPatient = cell(nPatientRows, 1);

% Stockage par projet (userCommands_Multi.m) : valeurs par défaut si absentes
if ~exist('StockageProjet', 'var'), StockageProjet = false; end
if ~exist('RecomputeAll', 'var'), RecomputeAll = false; end
RabFallbackPerPatient = cell(nPatientRows, 1); % côtés sans calibration SCoRE (repli sur Rab)
if ~isfolder(ResultsFolder), mkdir(ResultsFolder); end

% Base de données patient complète
if SaveDatabase
    if SkipKinematics
        warning(['SaveDatabase=true mais SkipKinematics=true : Trial.Segment/.Joint ', ...
            'seront vides dans PatientDatabase.mat (calcul cinematique saute).']);
    end
    if StockageProjet
        if ~isfolder(DatabaseFile), mkdir(DatabaseFile); end % un .mat par épaule dans ProjectFolder\Patients\
    else
        [dbFolder, dbName, dbExt] = fileparts(DatabaseFile);
    end
end

dataDirList = dir(DataFolder);
dataDirList = dataDirList([dataDirList.isdir] & ~startsWith({dataDirList.name}, '.'));

% Recalcul sur changement (PLAN_REFONTE.md, phase 4 ; Registre/ShoulderState.m) :
% une épaule n'est retraitée que si les sources de ses séances (C3D de
% Processed\, Session.xlsx, bornes des cycles) ou la version du code de
% l'étape 1 (Registre/CodeVersion.m) ont changé depuis son etat.json, ou si son
% .mat manque. RecomputeAll = true (userCommands_Multi.m) retraite tout ; un run
% interrompu reprend aux épaules sans état à jour. Annoncé avant de commencer.
VersionCode = CodeVersion(Folder.toolbox);
SourcesPerPatient = cell(nPatientRows, 1);
RaisonsEtape1 = repmat({'ancien stockage (parties) : tout est retraité'}, nPatientRows, 1);
aFaire = true(nPatientRows, 1);
if SaveDatabase && StockageProjet
    for iP = 1:nPatientRows
        pid = num2str(PatientSelection{iP, 1});
        m = find(endsWith({dataDirList.name}, ['_' pid]), 1);
        if isempty(m), RaisonsEtape1{iP} = 'dossier patient introuvable'; continue; end
        pf = fullfile(DataFolder, dataDirList(m).name);
        SourcesPerPatient{iP} = ShoulderState('sources', ...
            {findSessionFolder(pf, PatientSelection{iP, 3}), findSessionFolder(pf, PatientSelection{iP, 4})});
        dossierEpaule = fullfile(DatabaseFile, shoulderFolderName(PatientNumbers(iP), pid, parseSides(PatientSelection{iP, 2})));
        [aFaire(iP), RaisonsEtape1{iP}] = ShoulderState('etape1', dossierEpaule, SourcesPerPatient{iP}, VersionCode);
        if RecomputeAll && ~aFaire(iP), aFaire(iP) = true; RaisonsEtape1{iP} = 'recalcul forcé (RecomputeAll)'; end
    end
end
LignesAFaire = find(aFaire)';
nAFaire = numel(LignesAFaire);
fprintf('Étape 1 (traitement) : %d épaules à refaire sur %d', nAFaire, nPatientRows);
[raisonsU, ~, ir] = unique(RaisonsEtape1(aFaire));
for i = 1:numel(raisonsU), fprintf(' ; %s : %d', raisonsU{i}, sum(ir == i)); end
fprintf('\n');
nBatches = ceil(nAFaire / BatchSize);

% Fenêtre de progression, mise à jour en direct pendant le run
hWait = waitbar(0, sprintf('0/%d épaules traitées', nAFaire), 'Name', 'Pipeline multi-patients');
hWait.UserData = 0;
progressQueue = parallel.pool.DataQueue;
afterEach(progressQueue, @(~) updateProgressWaitbar(hWait, nAFaire));

% Redémarrage périodique du pool de workers parfor
PoolRestartEveryNBatches = 2;

for iBatch = 1:nBatches
    batchIdx       = LignesAFaire((iBatch-1)*BatchSize + 1 : min(iBatch*BatchSize, nAFaire));
    nBatchPatients = numel(batchIdx);

    if mod(iBatch - 1, PoolRestartEveryNBatches) == 0
        disp('  (redémarrage du pool de workers)');
        delete(gcp('nocreate'));
        % Taille du pool forcée à BatchSize
        parpool(BatchSize);
    end

    disp(' ');
    disp(['=== Paquet ', num2str(iBatch), '/', num2str(nBatches), ...
          ' (patients ', num2str(batchIdx(1)), '-', num2str(batchIdx(end)), ') ===']);

    % Accumulateurs propres à ce paquet uniquement
    BatchPatientInfos  = newPatientInfosStruct(nBatchPatients);
    BatchErrorLog      = cell(nBatchPatients, 1);
    BatchDataAvail     = cell(nBatchPatients, 1);
    if SaveDatabase
        BatchDatabase = newDatabaseStruct(nBatchPatients);
    end

    ticBatchProcessing = tic;
    parfor k = 1:nBatchPatients
        iP = batchIdx(k);
        numero = PatientNumbers(iP); % numéro du registre de l'épaule
        warning off;
        localErrors = {};
        localAvail  = struct([]);

        % Dossier patient
        patientID     = num2str(PatientSelection{iP, 1});
        sidesToReport = parseSides(PatientSelection{iP, 2});

        % Dossier "Nom_Prenom_ID" : l'ID doit terminer le nom
        matchIdx = find(endsWith({dataDirList.name}, ['_' patientID]));
        if isempty(matchIdx)
            warning('Dossier introuvable pour l''ID %s', patientID);
            localErrors{end+1} = sprintf('%s | dossier introuvable', patientID); %#ok<AGROW>
            BatchErrorLog{k} = localErrors;
            send(progressQueue, 1);
            continue;
        end
        patientName   = dataDirList(matchIdx(1)).name;
        patientFolder = fullfile(DataFolder, patientName);

        sessions = struct( ...
            'PRE',  findSessionFolder(patientFolder, PatientSelection{iP, 3}), ...
            'POST', findSessionFolder(patientFolder, PatientSelection{iP, 4}));
        numeroWrittenForThisRow = false;

        conditions = fieldnames(sessions);
        for iC = 1:length(conditions)
            condition   = conditions{iC};
            sessionPath = sessions.(condition);
            if isempty(sessionPath)
                warning('Session %s introuvable pour %s (%s)', condition, patientID, num2str(PatientSelection{iP, 2 + iC}));
                localErrors{end+1} = sprintf('%s | %s | session introuvable', patientID, condition); %#ok<AGROW>
                continue;
            end

            disp(' ');
            disp(['--- ', patientName, ' — ', condition, ' (', strjoin(sidesToReport, '/'), ') ---']);

            try
                FolderLocal      = Folder;
                FolderLocal.data = sessionPath;
                [Trial, Patient, Session, Pathology, c3dFiles] = runProtocol01(FolderLocal);

                if SaveDatabase
                    BatchDatabase(k).Numero    = numero;
                    BatchDatabase(k).PatientID = patientID;
                    BatchDatabase(k).Side      = sidesToReport;
                    BatchDatabase(k).(condition).Trial     = StripBtkFromTrial(FilterTrialForDatabase(Trial));
                    BatchDatabase(k).(condition).Patient   = Patient;
                    BatchDatabase(k).(condition).Session   = Session;
                    BatchDatabase(k).(condition).Pathology = Pathology;
                    BatchDatabase(k).(condition).Date      = sessionPath;
                end

                [~, sessionFolderName] = fileparts(sessionPath);
                examDate = [];
                dateDigits = regexp(sessionFolderName, '^\d{8}', 'match', 'once');
                if ~isempty(dateDigits)
                    try
                        examDate = datetime(dateDigits, 'InputFormat', 'yyyyMMdd');
                    catch
                        examDate = [];
                    end
                end

                % Côté de PatientSelection ('L'/'R') : Session.xlsx ne donne
                % qu'un côté par séance, faux pour une séance partagée
                % (post d'une épaule + pré de l'autre, ex. n°163 et n°190)
                info = ComputePatientInfos(Patient, Session, Pathology, examDate, strjoin(sidesToReport, ''));

                if isempty(BatchPatientInfos(k).PatientID)
                    BatchPatientInfos(k).PatientID  = patientID;
                    BatchPatientInfos(k).ID         = info.ID;
                    BatchPatientInfos(k).Gender     = info.Gender;
                    BatchPatientInfos(k).Laterality = info.Laterality;
                    BatchPatientInfos(k).ASA        = info.ASA;
                    BatchPatientInfos(k).Diagnostic      = info.Diagnostic;
                    BatchPatientInfos(k).PreviousSurgery = info.PreviousSurgery;
                    BatchPatientInfos(k).Age_PRE    = NaN; BatchPatientInfos(k).Age_POST    = NaN;
                    BatchPatientInfos(k).Height_PRE = NaN; BatchPatientInfos(k).Height_POST = NaN;
                    BatchPatientInfos(k).Mass_PRE   = NaN; BatchPatientInfos(k).Mass_POST   = NaN;
                    BatchPatientInfos(k).BMI_PRE    = NaN; BatchPatientInfos(k).BMI_POST    = NaN;
                    BatchPatientInfos(k).EVA_PRE    = '';  BatchPatientInfos(k).EVA_POST    = '';
                    BatchPatientInfos(k).EVA_PRE_fallback  = false;
                    BatchPatientInfos(k).EVA_POST_fallback = false;
                end

                BatchPatientInfos(k).(['EVA_', condition])             = info.EVA_formula;
                BatchPatientInfos(k).(['EVA_', condition, '_fallback']) = info.EVA_fallback;
                BatchPatientInfos(k).(['Age_', condition])    = info.Age;
                BatchPatientInfos(k).(['Height_', condition]) = info.Height;
                BatchPatientInfos(k).(['Mass_', condition])   = info.Mass;
                BatchPatientInfos(k).(['BMI_', condition])    = info.BMI;

                % Rapport de disponibilité des données
                avail = ComputeDataAvailability(Trial, Patient, Session, Pathology, c3dFiles, sidesToReport);
                avail.Numero   = '';
                avail.ID       = '';
                avail.IDRedCap = '';
                if ~numeroWrittenForThisRow
                    avail.Numero = numero;
                    avail.ID     = patientID;
                    numeroWrittenForThisRow = true;
                end
                avail.Examen = [upper(condition(1)), lower(condition(2:end))]; % 'Pre'/'Post'
                avail.Date   = PatientSelection{iP, 2 + iC};
                if isempty(localAvail)
                    localAvail = avail;
                else
                    localAvail(end+1) = avail; %#ok<AGROW>
                end

                disp('  -> OK');

            catch ME
                if ~isempty(ME.stack)
                    origin = sprintf('%s (ligne %d)', ME.stack(1).name, ME.stack(1).line);
                else
                    origin = 'origine inconnue';
                end
                warning('  ERREUR %s %s : %s [%s]', patientName, condition, ME.message, origin);
                localErrors{end+1} = sprintf('%s | %s | %s [%s]', patientName, condition, ME.message, origin); %#ok<AGROW>
            end
        end

        BatchErrorLog{k}  = localErrors;
        BatchDataAvail{k} = localAvail;
        send(progressQueue, 1);
    end
    tProcessing = toc(ticBatchProcessing);
    disp(['  Temps traitement (paquet) : ', num2str(tProcessing, '%.1f'), ' s']);

    PatientInfos(batchIdx)        = BatchPatientInfos;
    ErrorLogPerPatient(batchIdx)  = BatchErrorLog;
    DataAvailPerPatient(batchIdx) = BatchDataAvail;

    if SaveDatabase
        ticBatchSave = tic;
        if StockageProjet
            % Un .mat par épaule (même struct Database, 1x1), écrit en une
            % seule fois comme les parties : Patients\<n°>_<ID>_<côté>\<ID>_<côté>.mat
            for k = 1:nBatchPatients
                Database = BatchDatabase(k);
                if isempty(Database.Numero), continue; end % patient introuvable ou en erreur aux deux séances
                dossierEpaule = fullfile(DatabaseFile, shoulderFolderName(Database.Numero, Database.PatientID, Database.Side));
                if ~isfolder(dossierEpaule), mkdir(dossierEpaule); end
                % .mat anonymes (décision du 28.11.2026, Outils/AnonymiseShoulder.m) :
                % ni nom, ni prénom, ni date de naissance (l'âge reste) ; le
                % fichier du tuteur et le registre font le lien avec le patient
                [A, ~, restes] = AnonymiseShoulder(struct('Database', Database));
                if restes > 0, error('MAIN_MULTI:anonyme', '%s : nom encore présent après anonymisation', dossierEpaule); end
                save(fullfile(dossierEpaule, sprintf('%s_%s.mat', Database.PatientID, strjoin(Database.Side, ''))), ...
                    '-struct', 'A', '-v7.3', '-nocompression');
                RabFallbackPerPatient{batchIdx(k)} = rabFallbackSides(Database);
                % cycles.mat : extrait lu par les étapes 2 et 3 (cycles, PostureSummary,
                % Session, Patient, Pathology ; Traitement/ExtractCycles.m), avec la
                % disponibilité des données et les infos de l'épaule (controles.csv)
                [A, ~, restes] = AnonymiseShoulder(struct('Database', ExtractCycles(Database), ...
                    'Disponibilite', {BatchDataAvail{k}}, 'InfosPatient', BatchPatientInfos(k)));
                if restes > 0, error('MAIN_MULTI:anonyme', '%s : nom encore présent dans cycles.mat', dossierEpaule); end
                save(fullfile(dossierEpaule, 'cycles.mat'), '-struct', 'A', '-v7.3', '-nocompression');
                clear A
                % etat.json : sources et version du code de l'étape 1 ; une épaule
                % en erreur n'a pas d'état à jour et sera retraitée au prochain run
                if isempty(BatchErrorLog{k})
                    E = ShoulderState('lire', dossierEpaule);
                    E.sources = SourcesPerPatient{batchIdx(k)};
                    E.etape1 = struct('code', VersionCode.Etape1, 'commit', VersionCode.Commit, ...
                        'code_modifie_non_commite', VersionCode.Modifie, ...
                        'date', char(datetime('now', 'Format', 'yyyy-MM-dd''T''HH:mm:ss')));
                    E.anonyme = char(datetime('now', 'Format', 'yyyy-MM-dd''T''HH:mm:ss')); % .mat anonymes (lu par les archives du registre)
                    ShoulderState('ecrire', dossierEpaule, E);
                end
            end
        else
            Database = BatchDatabase; %#ok<NASGU>
            partFile = fullfile(dbFolder, sprintf('%s_part%dof%d%s', dbName, iBatch, nBatches, dbExt));
            save(partFile, 'Database', '-v7.3', '-nocompression');
        end
        clear Database BatchDatabase
        tSave = toc(ticBatchSave);
        disp(['  Temps sauvegarde (partie) : ', num2str(tSave, '%.1f'), ' s']);
    end
end

if isvalid(hWait)
    close(hWait);
end

ErrorLog  = [ErrorLogPerPatient{:}];
DataAvail = [DataAvailPerPatient{~cellfun(@isempty, DataAvailPerPatient)}];

if ~isempty(ErrorLog)
    disp(' ');
    disp('=== Patients avec erreurs ===');
    for i = 1:length(ErrorLog)
        disp(['  ', ErrorLog{i}]);
    end
end

% -------------------------------------------------------------------------
% EXPORT EXCEL
% -------------------------------------------------------------------------
% Stockage par projet : infos et disponibilité de toutes les épaules du projet
% (gardées dans leur cycles.mat), retraitées ou non ; replis sur Rab de même
ReplisRab = [RabFallbackPerPatient{:}];
if SaveDatabase && StockageProjet
    FichiersEpaules = epaulesTraitees(ShoulderFiles(DatabaseFile), DataFolder, SelectionComplete, NumerosComplets);
    [DataAvail, PatientInfos] = ReadShoulderSummaries(FichiersEpaules);
    Replis = cell(1, numel(FichiersEpaules));
    for i = 1:numel(FichiersEpaules)
        Dd = LoadShoulders(FichiersEpaules{i});
        for j = 1:numel(Dd), if ~isempty(Dd(j).Numero), Replis{i} = [Replis{i}, rabFallbackSides(Dd(j))]; end, end
    end
    ReplisRab = [Replis{:}];
end
ExportPatientInfos(PatientInfos, PatientInfosFile);
ExportDataAvailability(DataAvail, DataAvailabilityFile);

tTotal = toc(ticTotal);
disp(' ');
disp(['Temps total du run : ', num2str(tTotal, '%.1f'), ' s (', num2str(tTotal/60, '%.1f'), ' min)']);

% Stockage par projet : résumé du run (projet.json), pour savoir plus tard
% comment les .mat ont été calculés
if StockageProjet
    texte = @(x) strtrim(num2str(x));
    Epaules = struct('Numero', num2cell(PatientNumbers(:)), ...
        'ID', cellfun(texte, PatientSelection(:, 1), 'UniformOutput', false), ...
        'Cote', cellfun(texte, PatientSelection(:, 2), 'UniformOutput', false), ...
        'Pre', cellfun(texte, PatientSelection(:, 3), 'UniformOutput', false), ...
        'Post', cellfun(texte, PatientSelection(:, 4), 'UniformOutput', false));
    for iP = 1:nPatientRows
        Epaules(iP).Dossier = shoulderFolderName(PatientNumbers(iP), Epaules(iP).ID, parseSides(PatientSelection{iP, 2}));
    end
    WriteProjectSummary(ProjectFolder, struct('Projet', ProjectCode, 'Toolbox', Folder.toolbox, ...
        'DataFolder', longDataFolder, 'Epaules', Epaules, ...
        'ReplisRab', {ReplisRab}, 'Erreurs', {ErrorLog}, 'DureeMinutes', tTotal / 60));
end

if isfolder(ResultsFolder)
    cd(ResultsFolder);
end

if ispc
    system(sprintf('subst %s /d', shortDrive));
end

%% 2. Valeurs : cycles.mat de chaque épaule -> valeurs et courbes
% MAIN_MULTI.m doit être l'onglet actif dans l'éditeur MATLAB au moment où
% la section est lancée.
Folder.toolbox = resolveToolboxFolder();
addMultiPaths(Folder.toolbox);
run(fullfile(Folder.toolbox, 'Multi', 'userCommands_Multi.m')); % DatabaseFile, OutputFile, FunctionalOutputFile, CoRQualityOutputFile, CurveQualityOutputFile, ResultsFolder

% 2.0 Valeurs par épaule (Valeurs/ComputeShoulderValues.m) : chaque cycles.mat
% est lu une seule fois et passé à chaque module (Valeurs/+Modules, un par
% source du registre), en parallèle si un pool est ouvert (section 1). Les
% .mat écrits avant la phase 2 n'ont pas de cycles.mat :
% WriteCyclesFile(DatabaseFile) les écrit une fois (sinon le .mat complet est lu).
% Recalcul sur changement (phase 4, Valeurs/UpdateShoulderValues.m) : chaque
% famille est reprise dans valeurs.mat de l'épaule sauf si cycles.mat, les
% options (épaules asymptomatiques, seuil SCoRE) ou la version du module ont
% changé ; RecomputeAll = true refait tout. Annoncé avant de commencer.
% Épaules en attente (séance sans .mat des bornes des cycles, section 1) : dossier
% gardé, mais hors des valeurs, des Excels et du registre
FichiersEpaules = epaulesTraitees(ShoulderFiles(DatabaseFile), DataFolder, PatientSelection, PatientNumbers);
if isempty(FichiersEpaules), error('MAIN_MULTI:noDatabase', 'Aucune épaule dans %s', DatabaseFile); end
OptsValeurs = struct('AsymptomaticSelection', {AsymptomaticSelection}, 'ThresholdMM', 30);
if ~exist('RecomputeAll', 'var'), RecomputeAll = false; end
VersionCode = CodeVersion(Folder.toolbox);
OptsEmpreinte = optsFingerprint(OptsValeurs);
toutesFamilles = fieldnames(VersionCode.Familles)';
avecEtat = isfolder(DatabaseFile); % ancien stockage en parties : pas d'état par épaule
FamillesARefaire = repmat({toutesFamilles}, numel(FichiersEpaules), 1);
RaisonsEtape2 = repmat({'ancien stockage (parties) : tout est recalculé'}, numel(FichiersEpaules), 1);
for k = 1:numel(FichiersEpaules)
    if ~avecEtat, continue; end
    if RecomputeAll
        RaisonsEtape2{k} = 'recalcul forcé (RecomputeAll)';
    else
        [FamillesARefaire{k}, RaisonsEtape2{k}] = ShoulderState('etape2', fileparts(FichiersEpaules{k}), VersionCode, OptsEmpreinte);
    end
end
aRefaire = ~cellfun(@isempty, FamillesARefaire);
fprintf('Étape 2 (valeurs) : %d épaules à recalculer sur %d', sum(aRefaire), numel(FichiersEpaules));
[raisonsU, ~, ir] = unique(RaisonsEtape2(aRefaire));
for i = 1:numel(raisonsU), fprintf(' ; %s : %d', raisonsU{i}, sum(ir == i)); end
fprintf('\n');
ValeursEpaules = cell(numel(FichiersEpaules), 1);
pool = gcp('nocreate'); nWorkers = 0;
if ~isempty(pool), nWorkers = pool.NumWorkers; end
ticValeurs = tic;
parfor (k = 1:numel(FichiersEpaules), nWorkers)
    if avecEtat
        ValeursEpaules{k} = UpdateShoulderValues(FichiersEpaules{k}, OptsValeurs, VersionCode, OptsEmpreinte, FamillesARefaire{k});
    else
        ValeursEpaules{k} = ComputeShoulderValues(FichiersEpaules{k}, OptsValeurs);
    end
end
fprintf('Valeurs par épaule : %d épaules en %.1f s (%d recalculées, %d workers)\n', numel(FichiersEpaules), ...
    toc(ticValeurs), sum(aRefaire), nWorkers);
P = mergeShoulderValues(ValeursEpaules);
OptsContrib = struct('AsymptomaticSelection', {AsymptomaticSelection});

%% 2.1 Contrôles : qualité SCoRE, validité et contrôle des courbes
% CoR residual validation
[CoRRes, CoRAsym] = Modules.QualiteCoR.cohorte(P.QualiteCoR, CoRQualityOutputFile, ResultsFolder, 30, OptsContrib);

% Curve validity diagnostic (scores relatifs à la courbe moyenne de la cohorte)
[CurveQualRes, CurveQualAsym] = Modules.QualiteCourbes.cohorte(P.QualiteCourbes, CurveQualityOutputFile, ResultsFolder, OptsContrib);

% Contrôle des courbes patient par patient : sauts ±180°, forme, élévation 3D
% (Analyses/Controles/CheckCurvesFromDatabase.m : figures et QC_courbes.xlsx,
% non lus par le registre ; épaules de PostureDataFile, lit les cycles.mat)
[CurveQC, CurveQCSummary, CurveCycles] = CheckCurvesFromDatabase(DatabaseFile, PostureDataFile, CurveCheckFolder, CurveQualityOutputFile);

%% 2.2 Éligibilité controlatérale (épaules asymptomatiques)
EligRes = Modules.Eligibilite.cohorte(P.Eligibilite, ContralateralEligibilityFile, ResultsFolder);

%% 2.3 Courbes : contributions cliniques et fonctionnelles, brut, quaternions
% Valeurs et courbes lues sur le cycle retenu (meilleur des 3 cycles, alertes
% en console et colonnes Cycle_* / CycleAlert_*), voir Valeurs/BestCycle.m
% Courbes signées sans abs ni correction (Valeurs/Orientation.m)
% Clinical movement decomposition : HT, GH, ST, TX
[ClinRes, ClinAsym, ClinCurves, ClinAsymCurves] = Modules.Clinique.cohorte(P.Clinique, OutputFile, ResultsFolder, OptsContrib);

% Functional decomposition : HG, GH, ST, TX
[FuncRes, FuncAsym, FuncCurves, FuncAsymCurves] = Modules.Fonctionnel.cohorte(P.Fonctionnel, FunctionalOutputFile, ResultsFolder, OptsContrib);

% Données brutes : angles d'Euler X, Y, Z de HT, GH, ST et thorax, cycle retenu (registre)
RawCurves = Modules.Brut.cohorte(P.Brut);

% Angles 3D (quaternions) : angle de rotation total de HT, GH, ST, thorax et
% HG, sans séquence d'Euler, cycle retenu ; amplitude et pic (registre)
[QuatRes, QuatCurves] = Modules.Quaternion.cohorte(P.Quaternion);

%% 2.4 Posture
% Posture : inclinaison thoracique et classification de Moroder
[PostRes, PostAsym, PostThx, PostThxAsym] = Modules.Posture.cohorte(P.Posture, PostureOutputFile, ResultsFolder, OptsContrib);

%% 2.5 SHR 
% Robert-Lachaine et al. 2015 (Core/SHR/ComputeSHR.m, étape 1) : SHR moyen
% entre 30 et 90 deg de HT, montée et descente, cycle retenu, flexion et
% abduction ; les autres formules (familles A, B, C) sont des analyses du
% projet TPC2 : Analyses/F5_SHR/TPC2_SHR (SHRReportingPost)
SHRRes = Modules.SHR.cohorte(P.SHR);

%% 3. Registre : export des résultats par épaule et mise à jour du site
% Résultats et courbes des sections ci-dessus déjà lancées (une section non
% lancée est simplement absente de l'export) ; voir Registre/ExportRegistre.m
% Valeurs par défaut si userCommands_Multi.m a été lu avant leur ajout
if ~exist('RegistreFolder', 'var'), RegistreFolder = fullfile(ResultsFolder, 'Registre'); end
if ~exist('RegistreURL', 'var'),    RegistreURL    = 'http://127.0.0.1:8765';              end
RegTables = struct(); RegCourbes = struct();
if exist('ClinRes', 'var'),      RegTables.Clinique       = ClinRes;      end
if exist('FuncRes', 'var'),      RegTables.Fonctionnel    = FuncRes;      end
if exist('PostRes', 'var'),      RegTables.Posture        = PostRes;      end
if exist('CoRRes', 'var'),       RegTables.QualiteCoR     = CoRRes;       end
if exist('CurveQualRes', 'var'), RegTables.QualiteCourbes = CurveQualRes; end
% Épaules asymptomatiques et éligibilité controlatérale (rattachées à l'épaule opérée)
if exist('ClinAsym', 'var'),      RegTables.CliniqueAsym       = ClinAsym;      end
if exist('FuncAsym', 'var'),      RegTables.FonctionnelAsym    = FuncAsym;      end
if exist('PostAsym', 'var'),      RegTables.PostureAsym        = PostAsym;      end
if exist('CoRAsym', 'var'),       RegTables.QualiteCoRAsym     = CoRAsym;       end
if exist('CurveQualAsym', 'var'), RegTables.QualiteCourbesAsym = CurveQualAsym; end
if exist('EligRes', 'var'),       RegTables.Eligibilite        = EligRes;       end
if exist('ClinCurves', 'var'),     RegCourbes.Clinique        = ClinCurves;     end
if exist('FuncCurves', 'var'),     RegCourbes.Fonctionnel     = FuncCurves;     end
if exist('ClinAsymCurves', 'var'), RegCourbes.CliniqueAsym    = ClinAsymCurves; end
if exist('FuncAsymCurves', 'var'), RegCourbes.FonctionnelAsym = FuncAsymCurves; end
if exist('RawCurves', 'var'),      RegCourbes.Brut            = RawCurves;      end
if exist('QuatRes', 'var'),        RegTables.Quaternion       = QuatRes;        end
if exist('QuatCurves', 'var'),     RegCourbes.Quaternion      = QuatCurves;     end
if exist('SHRRes', 'var'),         RegTables.SHR              = SHRRes;         end
% Thorax en élévation (feuilles Thorax_Flexion_Signed de Posture_Summary.xlsx),
% sources Thorax et ThoraxAsym (Registre/ThoraxRows.m)
if exist('PostThx', 'var'),        RegTables.Thorax           = ThoraxRows(PostThx, false);    end
if exist('PostThxAsym', 'var'),    RegTables.ThoraxAsym       = ThoraxRows(PostThxAsym, true); end
% Disponibilité des données de toutes les épaules, gardée dans leur cycles.mat
% par la section 1 (controles.csv : le registre ne lit plus les Excels)
if ~exist('FichiersEpaules', 'var')
    FichiersEpaules = epaulesTraitees(ShoulderFiles(DatabaseFile), DataFolder, PatientSelection, PatientNumbers);
end
Disponibilite = ReadShoulderSummaries(FichiersEpaules);
ExportRegistre(RegistreFolder, RegTables, RegCourbes, ...
    struct('URL', RegistreURL, 'NbEpaules', size(PatientSelection, 1), 'CodeFolder', Folder.toolbox, ...
    'Disponibilite', Disponibilite));

% =========================================================================
%  UTILITAIRES
% =========================================================================

function toolboxFolder = resolveToolboxFolder()
% Chemin de Protocol01/ (2 niveaux au-dessus de ce script, dans Multi/).
% mfilename('fullpath') ne renvoie le vrai chemin de ce fichier que quand
% le script tourne dans son intégralité
candidate = fileparts(fileparts(mfilename('fullpath')));
if isfolder(fullfile(candidate, 'Multi', 'Valeurs'))
    toolboxFolder = candidate;
    return;
end
try
    candidate = fileparts(fileparts(matlab.desktop.editor.getActiveFilename()));
    if isfolder(fullfile(candidate, 'Multi', 'Valeurs'))
        toolboxFolder = candidate;
        return;
    end
catch
end
error('MAIN_MULTI:toolboxNotFound', ...
    ['Impossible de localiser Protocol01/ automatiquement (exécution par ', ...
     'section/sélection ?). Ouvre MAIN_MULTI.m dans l''éditeur ', ...
     '(onglet actif) avant de relancer une section, ou lance le script en entier (F5).']);
end

function drive = findFreeDriveLetter()
% Première lettre de lecteur libre, de Z: vers D: - ni disque/subst
% existant (isfolder), ni lecteur réseau mappé même déconnecté (net use).
[~, netOut] = system('net use');
for c = 'ZYXWVUTRQPONMLKJIHGFED'
    drive = [c, ':'];
    if ~isfolder([drive, '\']) && ~contains(netOut, drive, 'IgnoreCase', true)
        return;
    end
end
error('MAIN_MULTI:noFreeDrive', 'Aucune lettre de lecteur libre pour subst.');
end

function updateProgressWaitbar(hWait, total)
if ~isvalid(hWait)
    return;
end
n = hWait.UserData + 1;
hWait.UserData = n;
waitbar(min(n / max(total,1), 1), hWait, sprintf('%d/%d patients traités', n, total));
end

function s = newPatientInfosStruct(n)
s = struct('PatientID', {}, 'ID', {}, 'Gender', {}, 'Laterality', {}, 'ASA', {}, ...
    'Age_PRE', {}, 'Age_POST', {}, 'Height_PRE', {}, 'Height_POST', {}, ...
    'Mass_PRE', {}, 'Mass_POST', {}, 'BMI_PRE', {}, 'BMI_POST', {}, ...
    'EVA_PRE', {}, 'EVA_POST', {}, 'EVA_PRE_fallback', {}, 'EVA_POST_fallback', {}, ...
    'Diagnostic', {}, 'PreviousSurgery', {});
if n > 0
    s(n).PatientID = [];
end
end

function s = newDatabaseStruct(n)
s = struct('Numero', {}, 'PatientID', {}, 'Side', {}, 'PRE', {}, 'POST', {});
if n > 0
    s(n).Numero = [];
end
end

function sessionPath = findSessionFolder(patientFolder, dateOrYear)
sessionPath = '';
key = strtrim(num2str(dateOrYear));
if isempty(key), return; end

sessionList = dir(patientFolder);
sessionList = sessionList([sessionList.isdir] & ~startsWith({sessionList.name}, '.'));
matchIdx    = find(startsWith({sessionList.name}, key));
if isempty(matchIdx), return; end
if length(matchIdx) > 1
    warning('Plusieurs sessions correspondent à "%s" dans %s : ambigu, la première est utilisée', key, patientFolder);
end
sessionPath = fullfile(patientFolder, sessionList(matchIdx(1)).name);
end

% Lignes de PatientSelection dont une séance n'est pas encore traitée : dossier
% de la séance absent ou sans .mat (bornes des cycles) à sa racine. Motif :
% 'POST', 'PRE' ou 'PRE, POST'. Dossier patient introuvable : laissé au run,
% qui le signale.
function [attente, motifs] = seancesNonTraitees(DataFolder, PatientSelection)
n = size(PatientSelection, 1);
attente = false(n, 1); motifs = repmat({''}, n, 1);
d = dir(DataFolder); d = d([d.isdir] & ~startsWith({d.name}, '.'));
nomsSeances = {'PRE', 'POST'};
for iP = 1:n
    m = find(endsWith({d.name}, ['_' num2str(PatientSelection{iP, 1})]), 1);
    if isempty(m), continue; end
    pf = fullfile(DataFolder, d(m).name);
    manque = {};
    for iC = 1:2
        s = findSessionFolder(pf, PatientSelection{iP, 2 + iC});
        if isempty(s) || isempty(dir(fullfile(s, '*.mat'))), manque{end + 1} = nomsSeances{iC}; end %#ok<AGROW>
    end
    attente(iP) = ~isempty(manque);
    motifs{iP} = strjoin(manque, ', ');
end
end

% Fichiers des épaules du projet sans celles en attente (dossiers
% Patients\<n°>_<ID>_<côté> ; numéro lu au début du nom du dossier)
function F = epaulesTraitees(F, DataFolder, PatientSelection, PatientNumbers)
if isempty(F) || numel(PatientNumbers) ~= size(PatientSelection, 1), return; end
attente = seancesNonTraitees(DataFolder, PatientSelection);
if ~any(attente), return; end
garde = true(size(F));
for i = 1:numel(F)
    [~, dossier] = fileparts(fileparts(F{i}));
    garde(i) = ~ismember(str2double(extractBefore([dossier, '_'], '_')), PatientNumbers(attente));
end
F = F(garde);
end

function sides = parseSides(sideCode)
if isnumeric(sideCode)
    if sideCode == 1
        sideCode = 'L';
    elseif sideCode == 0
        sideCode = 'R';
    else
        error('Côté invalide : %g (attendu 0, 1, R, L ou RL)', sideCode);
    end
end
switch upper(strtrim(sideCode))
    case 'R',  sides = {'R'};
    case 'L',  sides = {'L'};
    case 'RL', sides = {'R', 'L'};
    otherwise
        error('Côté invalide : "%s" (attendu R, L ou RL)', sideCode);
end
end

function nom = shoulderFolderName(numero, patientID, sides)
% Dossier d'une épaule dans ProjectFolder\Patients\ : <n°>_<ID>_<côté>,
% numéro sur 3 chiffres pour garder l'ordre de la cohorte
nom = sprintf('%03d_%s_%s', numero, strtrim(num2str(patientID)), strjoin(sides, ''));
end

function replis = rabFallbackSides(d)
% Séances et côtés où la calibration SCoRE manque (cluster scapula ou humérus
% absent : rCsi / rCsj à NaN, voir Core/CoR/ComputeSCoRE.m) ; selon
% Processing.GJC.view, Core/DefineSegments.m y prend alors Rab
% (WriteProjectSummary garde le cas qui correspond à la vue du run)
replis = struct('Numero', {}, 'ID', {}, 'Cote', {}, 'Examen', {}, 'ScapulaAbsente', {}, 'HumerusAbsent', {});
for c = {'PRE', 'POST'}
    if ~isfield(d, c{1}) || ~isstruct(d.(c{1})) || ~isfield(d.(c{1}), 'Session') || ...
            ~isfield(d.(c{1}).Session, 'SCoRE') || ~isstruct(d.(c{1}).Session.SCoRE)
        continue;
    end
    S = d.(c{1}).Session.SCoRE;
    for s = d.Side
        if ~isfield(S, s{1}), continue; end
        scap = isfield(S.(s{1}), 'rCsi') && any(isnan(S.(s{1}).rCsi(:)));
        hum  = isfield(S.(s{1}), 'rCsj') && any(isnan(S.(s{1}).rCsj(:)));
        if scap || hum
            replis(end+1) = struct('Numero', d.Numero, 'ID', d.PatientID, 'Cote', s{1}, 'Examen', c{1}, ...
                'ScapulaAbsente', scap, 'HumerusAbsent', hum); %#ok<AGROW>
        end
    end
end
end

function h = optsFingerprint(Opts)
% Empreinte SHA-256 des options de l'étape 2 (recalcul quand elles changent)
md = java.security.MessageDigest.getInstance('SHA-256');
md.update(typecast(uint8(unicode2native(jsonencode(Opts), 'UTF-8')), 'int8'));
h = lower(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2)', 1, []));
end

function P = mergeShoulderValues(V)
% Parties de toutes les épaules concaténées par famille (Valeurs/MergeParts.m),
% dans l'ordre des épaules (ShoulderFiles)
familles = {'QualiteCoR', 'QualiteCourbes', 'Eligibilite', 'Clinique', 'Fonctionnel', 'Brut', 'Quaternion', 'Posture', 'SHR'};
P = struct();
for f = familles
    P.(f{1}) = [];
    for k = 1:numel(V)
        P.(f{1}) = MergeParts(P.(f{1}), V{k}.(f{1}));
    end
end
end

function addMultiPaths(toolbox)
% Dossiers du pipeline multi-patients (arborescence de PLAN_REFONTE.md) ;
% runProtocol01 ajoute ceux du traitement d'une séance (Core, Init, IO...)
multi = fullfile(toolbox, 'Multi');
addpath(multi);
addpath(fullfile(multi, 'Traitement'));
addpath(fullfile(multi, 'Valeurs'));
addpath(fullfile(multi, 'Registre'));
addpath(fullfile(multi, 'Outils'));
addpath(fullfile(multi, 'Analyses', 'Controles'));
end
