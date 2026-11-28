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
%                  3. nom et prénom remplacés par ANONYME dans tout texte de
%                     la structure (chemins des dossiers, commentaires),
%                     mot entier, sans tenir compte de la casse.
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

noms = {};
if isfield(S, 'Database')
    for i = 1:numel(S.Database)
        for c = {'PRE', 'POST'}
            if ~isfield(S.Database(i), c{1}) || ~isstruct(S.Database(i).(c{1})) || ...
                    ~isfield(S.Database(i).(c{1}), 'Patient') || ~isstruct(S.Database(i).(c{1}).Patient)
                continue;
            end
            P = S.Database(i).(c{1}).Patient;
            for f = {'lastname', 'firstname'}
                if isfield(P, f{1})
                    noms = [noms, jetons(P.(f{1}))]; %#ok<AGROW>
                    P.(f{1}) = ''; % champ gardé vide : ComputePatientInfos le lit (initiales vides)
                end
            end
            if isfield(P, 'dob')
                P.age = ageExamen(P.dob, S.Database(i).(c{1}));
                P = rmfield(P, 'dob');
            end
            S.Database(i).(c{1}).Patient = P;
        end
    end
end
if isfield(S, 'InfosPatient') && isstruct(S.InfosPatient) && isfield(S.InfosPatient, 'ID')
    [S.InfosPatient.ID] = deal('');
end

noms = unique(noms);
motif = '';
if ~isempty(noms)
    % mot entier : ni lettre (accents compris) ni chiffre avant ou après
    alt = strjoin(cellfun(@(x) regexptranslate('escape', x), noms, 'UniformOutput', false), '|');
    motif = ['(?<![\p{L}\d])(', alt, ')(?![\p{L}\d])'];
end
n = 0;
if ~isempty(motif)
    [S, n] = remplacer(S, motif);
    [~, restes] = remplacer(S, motif);
else
    restes = 0;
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
% Nom complet et chacun de ses mots (séparés par espace, tiret, apostrophe)
if isstring(t), t = char(strjoin(t, ' ')); end
if ~ischar(t), j = {}; return; end
t = strtrim(t);
if isempty(t), j = {}; return; end
m = regexp(t, '[\s\-''’_]+', 'split');
m = m(cellfun(@numel, m) >= 2);
j = [{t}, m];
end

function [x, n] = remplacer(x, motif)
% Remplace le motif dans tous les textes de x (struct, cellule, char,
% string), récursivement ; n = nombre de textes modifiés
n = 0;
if ischar(x)
    y = regexprep(x, motif, 'ANONYME', 'ignorecase');
    if ~isequal(y, x), n = 1; x = y; end
elseif isstring(x)
    y = regexprep(x, motif, 'ANONYME', 'ignorecase');
    n = sum(y(:) ~= x(:)); x = y;
elseif iscell(x)
    for k = 1:numel(x)
        [x{k}, m] = remplacer(x{k}, motif); n = n + m;
    end
elseif isstruct(x)
    f = fieldnames(x);
    for k = 1:numel(x)
        for i = 1:numel(f)
            v = x(k).(f{i});
            if isnumeric(v) || islogical(v), continue; end
            [v, m] = remplacer(v, motif);
            if m, x(k).(f{i}) = v; n = n + m; end
        end
    end
elseif istable(x)
    for i = 1:width(x)
        v = x.(i);
        if isnumeric(v) || islogical(v), continue; end
        [v, m] = remplacer(v, motif);
        if m, x.(i) = v; n = n + m; end
    end
end
end
