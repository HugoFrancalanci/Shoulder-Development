% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Copie anonyme des variables d'un .mat d'épaule (.mat complet
%                ou cycles.mat), pour les archives et le dépôt des .mat
%                (DepositShoulderFiles.m) : aucun nom dans une archive.
%                  1. séances PRE et POST : Patient.lastname et
%                     Patient.firstname vidés (champs gardés, lus par
%                     ComputePatientInfos), Patient.dob remplacée par
%                     Patient.age, âge à l'examen en années calculé comme à
%                     l'étape 2 (lu par Modules/Eligibilite.m) ;
%                  2. InfosPatient.ID (initiales) vidé ;
%                  3. dans tout texte de la structure : segment de chemin du
%                     dossier du patient (« NOM Prénom_<ID> » du dossier
%                     Data, orthographe quelconque) remplacé par
%                     ANONYME_<ID> ; nom et prénom de Session.xlsx
%                     remplacés par ANONYME, mot entier, sans tenir compte
%                     de la casse (particules et mots de moins de 3 lettres
%                     seulement dans le nom complet).
%                Le calcul n'utilise ces champs qu'à l'étape 1 (âge,
%                initiales) : la copie se relit par l'étape 2 comme
%                l'original.
% -------------------------------------------------------------------------
% Inputs  : S (struct) variables du .mat (load), Database et, pour
%           cycles.mat, Disponibilite et InfosPatient
% Outputs : S (struct) même structure, anonyme ; n (double) nombre de
%           textes remplacés ; restes (double) occurrences encore trouvées
%           après remplacement (0 attendu)
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function [S, n, restes] = AnonymiseShoulder(S)

noms = {}; ids = {}; nChamps = 0;
if isfield(S, 'Database')
    for i = 1:numel(S.Database)
        if isfield(S.Database(i), 'PatientID') && ~isempty(S.Database(i).PatientID)
            ids{end + 1} = strtrim(char(string(S.Database(i).PatientID))); %#ok<AGROW>
        end
        for c = {'PRE', 'POST'}
            if ~isfield(S.Database(i), c{1}) || ~isstruct(S.Database(i).(c{1})) || ...
                    ~isfield(S.Database(i).(c{1}), 'Patient') || ~isstruct(S.Database(i).(c{1}).Patient)
                continue;
            end
            P = S.Database(i).(c{1}).Patient;
            for f = {'lastname', 'firstname'}
                if isfield(P, f{1})
                    noms = [noms, jetons(P.(f{1}))]; %#ok<AGROW>
                    if ~isempty(P.(f{1})), nChamps = nChamps + 1; end
                    P.(f{1}) = ''; % champ gardé vide : ComputePatientInfos le lit (initiales vides)
                end
            end
            if isfield(P, 'dob')
                P.age = ageExamen(P.dob, S.Database(i).(c{1}));
                P = rmfield(P, 'dob'); nChamps = nChamps + 1;
            end
            S.Database(i).(c{1}).Patient = P;
        end
    end
end
if isfield(S, 'InfosPatient') && isstruct(S.InfosPatient) && isfield(S.InfosPatient, 'ID')
    if any(~cellfun(@isempty, {S.InfosPatient.ID})), nChamps = nChamps + 1; end
    [S.InfosPatient.ID] = deal('');
end

% Motifs : (1) segment de chemin du dossier du patient dans Data, qui finit
% par _<ID> (« NOM Prénom_<ID> ») : remplacé en entier par ANONYME_<ID>,
% quelle que soit l'orthographe du nom dans le dossier (accents, autre
% prénom, ordre) ; (2) nom et prénom de Session.xlsx, mot entier (ni lettre,
% accents compris, ni chiffre avant ou après), dans tout texte
motifs = {}; rempl = {};
for id = unique(ids)
    e = regexptranslate('escape', id{1});
    motifs{end + 1} = ['(?<=[\\/])(?!ANONYME_', e, '(?:[\\/]|$))[^\\/]*_', e, '(?=[\\/]|$)']; %#ok<AGROW>
    rempl{end + 1} = ['ANONYME_', id{1}]; %#ok<AGROW>
end
noms = unique(noms);
if ~isempty(noms)
    alt = strjoin(cellfun(@(x) regexptranslate('escape', x), noms, 'UniformOutput', false), '|');
    % lettres écrites en plages : MATLAB ne connaît pas \p{L} (« Omarthrose »
    % devenait « OmarthANONYME » pour un prénom Rose, correction du 28.11.2026)
    lettre = '[A-Za-z0-9À-ÖØ-öø-ÿŒœ]';
    motifs{end + 1} = ['(?<!', lettre, ')(', alt, ')(?!', lettre, ')'];
    rempl{end + 1} = 'ANONYME';
end
n = nChamps; restes = 0;
if ~isempty(motifs)
    [S, m] = remplacer(S, motifs, rempl);
    n = n + m;
    [~, restes] = remplacer(S, motifs, rempl);
end
end

% =========================================================================
function a = ageExamen(dob, seance)
% Âge à l'examen en années, même règle que l'étape 2 (Modules/Eligibilite.m,
% getAgeGenderForCondition, puis ComputePatientInfos.m) : date du nom du
% dossier de la séance (8 premiers chiffres), à défaut Session.date
a = NaN;
examDate = [];
if isfield(seance, 'Date') && ischar(seance.Date)
    [~, nomSeance] = fileparts(seance.Date);
    chiffres = regexp(nomSeance, '^\d{8}', 'match', 'once');
    if ~isempty(chiffres)
        try, examDate = datetime(chiffres, 'InputFormat', 'yyyyMMdd'); catch, examDate = []; end
    end
end
if isempty(examDate) && isfield(seance, 'Session') && isfield(seance.Session, 'date')
    examDate = seance.Session.date;
end
try
    a = years(examDate - dob);
catch
end
end

function j = jetons(t)
% Nom complet et chacun de ses mots (séparés par espace, tiret, apostrophe),
% sauf les particules et les mots de moins de 3 lettres : seuls, ce sont
% des mots courants (« Réparation de coiffe » ne doit pas devenir
% « Réparation ANONYME coiffe », correction du 28.11.2026) ; ils restent
% remplacés dans le nom complet
particules = {'de', 'du', 'des', 'la', 'le', 'les', 'di', 'da', 'dal', 'del', 'della', 'van', 'von', 'der', ...
    'den', 'ten', 'ter', 'do', 'dos', 'das', 'el', 'al', 'y', 'e', 'd', 'l', 'st', 'mc', 'mac'};
if isstring(t), t = char(strjoin(t, ' ')); end
if ~ischar(t), j = {}; return; end
t = strtrim(t);
if isempty(t) || any(strcmpi(t, particules)), j = {}; return; end
m = regexp(t, '[\s\-''’_]+', 'split');
m = m(cellfun(@numel, m) >= 3 & ~ismember(lower(m), particules));
j = [{t}, m];
end

function [x, n] = remplacer(x, motifs, rempl)
% Applique les motifs (dans l'ordre) à tous les textes de x (struct,
% cellule, char, string), récursivement ; n = nombre de textes modifiés
n = 0;
if ischar(x)
    y = regexprep(x, motifs, rempl, 'ignorecase');
    if ~isequal(y, x), n = 1; x = y; end
elseif isstring(x)
    y = regexprep(x, motifs, rempl, 'ignorecase');
    n = sum(y(:) ~= x(:)); x = y;
elseif iscell(x)
    for k = 1:numel(x)
        [x{k}, m] = remplacer(x{k}, motifs, rempl); n = n + m;
    end
elseif isstruct(x)
    f = fieldnames(x);
    for k = 1:numel(x)
        for i = 1:numel(f)
            v = x(k).(f{i});
            if isnumeric(v) || islogical(v), continue; end
            [v, m] = remplacer(v, motifs, rempl);
            if m, x(k).(f{i}) = v; n = n + m; end
        end
    end
elseif istable(x)
    for i = 1:width(x)
        v = x.(i);
        if isnumeric(v) || islogical(v), continue; end
        [v, m] = remplacer(v, motifs, rempl);
        if m, x.(i) = v; n = n + m; end
    end
end
end
