% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
%                https://www.unige.ch/medecine/chiru/en/research-groups/nicolas-holzer-et-florent-moissenet
% License    :   Creative Commons Attribution-NonCommercial 4.0 International License
%                https://creativecommons.org/licenses/by-nc/4.0/legalcode
% Source code:   To be defined
% Reference  :   To be defined
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Compare les sorties d'un run des valeurs (dossier Valeurs\
%                d'un projet) à une référence figée de même structure
%                (Multi/PLAN_REFONTE.md, contrôle de chaque phase) :
%                  - Registre\resultats.csv : une valeur par clé (source,
%                    numero, patient_id, cote, tache, moment, variable) ;
%                  - Registre\courbes.csv : une courbe par clé (source,
%                    numero, patient_id, cote, tache, moment, articulation),
%                    comparée point par point (p0..p100) ;
%                  - Excels *_Summary.xlsx de la référence : chaque feuille,
%                    lignes appariées par les colonnes d'identité (Numero,
%                    PatientID, Side, Task, Condition...), chaque cellule.
%                Nombres : écart accepté si |valeur - référence| <=
%                TolAbs + TolRel * |référence| ; textes : identiques ; vide,
%                NaN et texte vide sont équivalents. Une clé de la référence
%                absente du dossier est « manquante », une clé du dossier
%                absente de la référence est « en trop ».
%
%                Sous-ensemble d'épaules (run d'essai, EPAULE_LIGNES) : la
%                référence est réduite aux épaules du dossier (numéros lus
%                dans son resultats.csv), et les feuilles Excel sans colonne
%                d'épaule (statistiques sur toute la cohorte) ne sont pas
%                comparées (remarque dans le résumé).
%
%                Exemples :
%                  R = CompareToReference(fullfile(ProjectFolder, 'Valeurs'), RefFolder);
%                  R = CompareToReference(Dossier, RefFolder, struct('TolAbs', 1e-4, ...
%                      'FichierRapport', fullfile(Dossier, 'Ecarts_reference.csv')));
% -------------------------------------------------------------------------
% Inputs  : Dossier    (char) dossier Valeurs\ du run à contrôler
%           Reference  (char) dossier de référence (même structure)
%           Opts       (struct, optionnel)
%             TolAbs         tolérance absolue (défaut 1e-6)
%             TolRel         tolérance relative (défaut 1e-6)
%             Numeros        épaules comparées : 'auto' (défaut, celles du
%                            dossier), 'toutes' ou vecteur de numéros
%             Excels         noms des Excels (défaut : *_Summary.xlsx de la
%                            référence) ; {} pour ne comparer que le Registre
%             Exclure        sources du Registre (colonne source), Excels ou
%                            feuilles ('Fichier.xlsx>Feuille' ou 'Feuille')
%                            non comparés (défaut {}) ; ex. {'QualiteCourbes',
%                            'QualiteCourbesAsym', 'CurveQuality_Summary.xlsx'}
%                            sur un sous-ensemble : leurs mesures sont relatives
%                            à la courbe moyenne de la cohorte du run
%             MaxEcarts      nombre maximal de lignes d'écart gardées
%                            (défaut 1e5 ; tous les écarts sont comptés)
%             FichierRapport (char) écrit les écarts (csv) et le résumé
%                            (_resume.csv) ; '' (défaut) pour ne rien écrire
%             Afficher       true (défaut) : résumé en console
% Outputs : Rapport (struct)
%             Resume  table, une ligne par fichier / feuille : comparées,
%                     écarts, manquantes, en trop, écart max, remarque
%             Ecarts  table, une ligne par valeur / point / cellule hors
%                     tolérance ou manquant : fichier, feuille, clé, champ,
%                     point, référence, valeur, écart
%             Identique (logical) aucun écart, aucune manquante, aucune en trop
%             Numeros   épaules comparées ([] = toutes)
% -------------------------------------------------------------------------
% Dependencies : None
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function Rapport = CompareToReference(Dossier, Reference, Opts)

if nargin < 3, Opts = struct(); end
Opts = defaut(Opts, 'TolAbs', 1e-6);
Opts = defaut(Opts, 'TolRel', 1e-6);
Opts = defaut(Opts, 'Numeros', 'auto');
Opts = defaut(Opts, 'Excels', []);
Opts = defaut(Opts, 'MaxEcarts', 1e5);
Opts = defaut(Opts, 'Exclure', {});
Opts.Exclure = cellstr(Opts.Exclure);
Opts = defaut(Opts, 'FichierRapport', '');
Opts = defaut(Opts, 'Afficher', true);
assert(isfolder(Dossier), 'CompareToReference : dossier introuvable (%s)', Dossier);
assert(isfolder(Reference), 'CompareToReference : référence introuvable (%s)', Reference);

Acc = struct('Resume', {{}}, 'Ecarts', {{}}, 'nEcarts', 0, 'Max', Opts.MaxEcarts);

% Épaules comparées
numeros = [];
fRes = fullfile(Dossier, 'Registre', 'resultats.csv');
if ischar(Opts.Numeros) || isstring(Opts.Numeros)
    if strcmpi(Opts.Numeros, 'auto') && isfile(fRes)
        T = lireCsv(fRes);
        numeros = unique(str2double(T.numero(T.numero ~= "")));
        Tref = lireCsv(fullfile(Reference, 'Registre', 'resultats.csv'));
        if all(ismember(unique(str2double(Tref.numero(Tref.numero ~= ""))), numeros))
            numeros = []; % mêmes épaules que la référence : aucune réduction
        end
    end
else
    numeros = Opts.Numeros(:)';
end
% Identifiants patient de ces épaules (feuilles Excel sans colonne Numero)
ids = strings(0, 1);
if ~isempty(numeros)
    Tref = lireCsv(fullfile(Reference, 'Registre', 'resultats.csv'));
    ids = unique(Tref.patient_id(ismember(str2double(Tref.numero), numeros)));
end

% -------------------------------------------------------------------------
% Registre\resultats.csv
% -------------------------------------------------------------------------
cleRes = {'source', 'numero', 'patient_id', 'cote', 'tache', 'moment', 'variable'};
[R, D, remarque] = lirePaire(Reference, Dossier, fullfile('Registre', 'resultats.csv'));
if ~isempty(R)
    [R, D] = reduire(R, D, numeros);
    [R, D, remarque] = exclure(R, D, Opts.Exclure);
    kR = cle(R, cleRes); kD = cle(D, cleRes);
    [Acc, nMq, nTr] = manquants(Acc, 'resultats.csv', '', kR, kD);
    [tf, loc] = ismember(kR, kD);
    vR = R.valeur(tf); vD = D.valeur(loc(tf)); k = kR(tf);
    [ok, ecart] = egal(vR, vD, Opts);
    Acc = ajouterEcarts(Acc, 'resultats.csv', '', k, R.variable(tf), NaN, vR, vD, ecart, ~ok);
    Acc = resume(Acc, 'resultats.csv', '', numel(k), sum(~ok), nMq, nTr, ecart(~ok), remarque);
else
    Acc = resume(Acc, 'resultats.csv', '', 0, 0, 0, 0, [], remarque);
end

% -------------------------------------------------------------------------
% Registre\courbes.csv (101 points par courbe)
% -------------------------------------------------------------------------
cleCou = {'source', 'numero', 'patient_id', 'cote', 'tache', 'moment', 'articulation'};
[R, D, remarque] = lirePaire(Reference, Dossier, fullfile('Registre', 'courbes.csv'));
if ~isempty(R)
    [R, D] = reduire(R, D, numeros);
    [R, D, remarque] = exclure(R, D, Opts.Exclure);
    kR = cle(R, cleCou); kD = cle(D, cleCou);
    [Acc, nMq, nTr] = manquants(Acc, 'courbes.csv', '', kR, kD);
    [tf, loc] = ismember(kR, kD);
    pts = compose('p%d', 0:100);
    YR = str2double(R{tf, pts}); YD = str2double(D{loc(tf), pts});
    k = kR(tf);
    [ok, ecart] = egalNum(YR, YD, Opts);
    [iC, iP] = find(~ok);
    Acc = ajouterEcarts(Acc, 'courbes.csv', '', k(iC), R.articulation(find(tf)), iP - 1, ...
        YR(sub2ind(size(YR), iC, iP)), YD(sub2ind(size(YD), iC, iP)), ecart(sub2ind(size(ecart), iC, iP)), true(numel(iC), 1), iC);
    Acc = resume(Acc, 'courbes.csv', '', numel(YR), sum(~ok(:)), nMq * 101, nTr * 101, ecart(~ok), ...
        sprintf('%s%d courbes, %d hors tolérance', remarque, numel(k), sum(any(~ok, 2))));
else
    Acc = resume(Acc, 'courbes.csv', '', 0, 0, 0, 0, [], remarque);
end

% -------------------------------------------------------------------------
% Excels Summary
% -------------------------------------------------------------------------
excels = Opts.Excels;
if isempty(excels) && ~iscell(excels)
    f = dir(fullfile(Reference, '*_Summary.xlsx'));
    excels = sort({f.name});
end
for ie = 1:numel(excels)
    nom = excels{ie};
    if ismember(nom, Opts.Exclure), Acc = resume(Acc, nom, '', 0, 0, 0, 0, [], 'exclu (Opts.Exclure)'); continue; end
    fR = fullfile(Reference, nom); fD = fullfile(Dossier, nom);
    if ~isfile(fR), Acc = resume(Acc, nom, '', 0, 0, 0, 0, [], 'absent de la référence'); continue; end
    if ~isfile(fD), Acc = resume(Acc, nom, '', 0, 0, 0, 0, [], 'absent du dossier'); continue; end
    feuillesR = cellstr(sheetnames(fR)); feuillesD = cellstr(sheetnames(fD));
    enTrop = setdiff(feuillesD, feuillesR);
    for i = 1:numel(enTrop), Acc = resume(Acc, nom, enTrop{i}, 0, 0, 0, 0, [], 'feuille en trop (absente de la référence)'); end
    for is = 1:numel(feuillesR)
        fe = feuillesR{is};
        if any(ismember({fe, [nom, '>', fe]}, Opts.Exclure)), Acc = resume(Acc, nom, fe, 0, 0, 0, 0, [], 'exclu (Opts.Exclure)'); continue; end
        if ~ismember(fe, feuillesD), Acc = resume(Acc, nom, fe, 0, 0, 0, 0, [], 'feuille manquante dans le dossier'); continue; end
        Acc = comparerFeuille(Acc, fR, fD, nom, fe, numeros, ids, Opts);
    end
end

% -------------------------------------------------------------------------
% Rapport
% -------------------------------------------------------------------------
Rapport.Resume = cell2table(vertcat(Acc.Resume{:}), 'VariableNames', ...
    {'Fichier', 'Feuille', 'Comparees', 'Ecarts', 'Manquantes', 'EnTrop', 'EcartMax', 'Remarque'});
if isempty(Acc.Ecarts)
    Rapport.Ecarts = cell2table(cell(0, 8), 'VariableNames', ...
        {'Fichier', 'Feuille', 'Cle', 'Champ', 'Point', 'Reference', 'Valeur', 'Ecart'});
else
    Rapport.Ecarts = vertcat(Acc.Ecarts{:});
end
remarquesBloquantes = contains(Rapport.Resume.Remarque, {'absent', 'manquante', 'en trop', 'un seul côté'});
Rapport.Identique = Acc.nEcarts == 0 && all(Rapport.Resume.Ecarts == 0) && ...
    all(Rapport.Resume.Manquantes == 0) && all(Rapport.Resume.EnTrop == 0) && ~any(remarquesBloquantes);
Rapport.Numeros = numeros;
Rapport.Dossier = Dossier; Rapport.Reference = Reference; Rapport.Opts = Opts;

if ~isempty(Opts.FichierRapport)
    [d, n] = fileparts(Opts.FichierRapport);
    if ~isempty(d) && ~isfolder(d), mkdir(d); end
    writetable(Rapport.Ecarts, Opts.FichierRapport, 'Encoding', 'UTF-8');
    writetable(Rapport.Resume, fullfile(d, [n, '_resume.csv']), 'Encoding', 'UTF-8');
end
if Opts.Afficher
    fprintf('\nComparaison à la référence\n  dossier   : %s\n  référence : %s\n', Dossier, Reference);
    if isempty(numeros), fprintf('  épaules   : toutes\n');
    else, fprintf('  épaules   : %d (n° %s)\n', numel(numeros), mat2str(numeros)); end
    fprintf('  tolérance : %g + %g x |référence|\n\n', Opts.TolAbs, Opts.TolRel);
    disp(Rapport.Resume);
    if Rapport.Identique
        fprintf('Aucun écart.\n');
    else
        fprintf('%d écarts ou valeurs manquantes (%d gardés dans Rapport.Ecarts).\n', ...
            sum(Rapport.Resume.Ecarts) + sum(Rapport.Resume.Manquantes) + sum(Rapport.Resume.EnTrop), height(Rapport.Ecarts));
    end
end
end

% =========================================================================
%  Feuilles Excel
% =========================================================================
function Acc = comparerFeuille(Acc, fR, fD, nom, fe, numeros, ids, Opts)
CR = readcell(fR, 'Sheet', fe); CD = readcell(fD, 'Sheet', fe);
if isempty(CR) && isempty(CD), Acc = resume(Acc, nom, fe, 0, 0, 0, 0, [], 'feuille vide'); return; end
if isempty(CR) || isempty(CD), Acc = resume(Acc, nom, fe, 0, 0, 0, 0, [], 'feuille vide d''un seul côté'); return; end
% En-têtes : lignes 1 à la plus remplie des 3 premières (DataAvailability
% et PatientInfos ont une ligne de groupes au-dessus des sous-en-têtes) ;
% lignes entièrement vides (espacement entre épaules) retirées
lR = ligneEntete(CR); lD = ligneEntete(CD);
[hR, cR] = entetes(CR(1:lR, :)); hD = entetes(CD(1:lD, :));
CR = sansVides(CR(lR+1:end, :)); CD = sansVides(CD(lD+1:end, :));
remarque = '';
colMq = setdiff(hR, hD, 'stable'); colTr = setdiff(hD, hR, 'stable');
if ~isempty(colMq), remarque = [remarque, 'colonnes manquantes : ', strjoin(colMq, ' '), ' ; ']; end
if ~isempty(colTr), remarque = [remarque, 'colonnes en trop : ', strjoin(colTr, ' '), ' ; ']; end

% Colonnes d'identité (appariement des lignes) ; Numero / ID vides sous la
% première ligne d'une épaule (DataAvailability) : recopiés vers le bas
% (en-têtes comparés sans accents ni espaces : Numéro, ID Cinésiologie)
idCanon = {'numero', 'patientid', 'idcinesiologie', 'id', 'idredcap', 'side', 'cote', 'task', 'tache', ...
    'condition', 'examen', 'session', 'metric', 'mesure', 'joint', 'articulation', 'dof'};
idCols = {}; idCan = {};
for i = 1:numel(idCanon)
    j = find(strcmp(cR, idCanon{i}), 1);
    if ~isempty(j) && ismember(hR{j}, hD), idCols{end+1} = hR{j}; idCan{end+1} = idCanon{i}; end %#ok<AGROW>
end
% ID Cinésiologie présent : la colonne ID (initiales) n'entre pas dans la clé
if ismember('idcinesiologie', idCan), garde = ~strcmp(idCan, 'id'); idCols = idCols(garde); idCan = idCan(garde); end
CR = recopier(CR, hR, idCols, idCan); CD = recopier(CD, hD, idCols, idCan);
colNum = idCols(strcmp(idCan, 'numero'));
colID  = idCols(ismember(idCan, {'patientid', 'idcinesiologie', 'id'}));

% Réduction aux épaules comparées
if ~isempty(numeros)
    if ~isempty(colNum)
        CR = CR(ismember(nombres(CR(:, strcmp(hR, colNum{1}))), numeros), :);
        CD = CD(ismember(nombres(CD(:, strcmp(hD, colNum{1}))), numeros), :);
    elseif ~isempty(colID)
        c = colID{1};
        CR = CR(ismember(textes(CR(:, strcmp(hR, c))), ids), :);
        CD = CD(ismember(textes(CD(:, strcmp(hD, c))), ids), :);
    else
        Acc = resume(Acc, nom, fe, 0, 0, 0, 0, [], 'feuille sans colonne d''épaule (cohorte entière), non comparée sur un sous-ensemble');
        return;
    end
end

% Clés des lignes : colonnes d'identité, ou rang de la ligne ; numéro
% d'occurrence ajouté pour les clés répétées
if isempty(idCols)
    kR = compose("ligne %d", (1:size(CR, 1))'); kD = compose("ligne %d", (1:size(CD, 1))');
else
    kR = cleCellules(CR, hR, idCols); kD = cleCellules(CD, hD, idCols);
end
kR = occurrences(kR); kD = occurrences(kD);
[Acc, nMq, nTr] = manquants(Acc, nom, fe, kR, kD);
[tf, loc] = ismember(kR, kD);
colonnes = setdiff(intersect(hR, hD, 'stable'), idCols, 'stable');
nComp = 0; nEc = 0; ecMax = [];
for ic = 1:numel(colonnes)
    vR = CR(tf, strcmp(hR, colonnes{ic})); vD = CD(loc(tf), strcmp(hD, colonnes{ic}));
    [ok, ecart] = egalCellules(vR, vD, Opts);
    k = kR(tf);
    Acc = ajouterEcarts(Acc, nom, fe, k, repmat(string(colonnes{ic}), numel(k), 1), NaN, ...
        texteCellules(vR), texteCellules(vD), ecart, ~ok);
    nComp = nComp + numel(ok); nEc = nEc + sum(~ok); ecMax = [ecMax; ecart(~ok)]; %#ok<AGROW>
end
Acc = resume(Acc, nom, fe, nComp, nEc, nMq * numel(colonnes), nTr * numel(colonnes), ecMax, remarque);
end

function l = ligneEntete(C)
% dernière ligne d'en-tête : la plus remplie des 3 premières (la première en cas d'égalité)
n = zeros(min(3, size(C, 1)), 1);
for i = 1:numel(n), n(i) = sum(~cellfun(@vide, C(i, :))); end
l = find(n == max(n), 1);
end

function [h, c] = entetes(L)
% h : nom de chaque colonne (textes des lignes d'en-tête joints par « / »),
% c : forme canonique de la partie qui nomme une colonne d'identité
% (Numéro -> numero), sinon du nom complet
n = size(L, 2); h = cell(1, n); c = cell(1, n);
for j = 1:n
    parts = {};
    for i = 1:size(L, 1), if ~vide(L{i, j}), parts{end+1} = strtrim(texte1(L{i, j})); end, end %#ok<AGROW>
    if isempty(parts), h{j} = sprintf('Col%d', j); else, h{j} = strjoin(parts, ' / '); end
    cp = canon(parts);
    k = find(ismember(cp, {'numero', 'patientid', 'idcinesiologie', 'id', 'idredcap', 'side', 'cote', ...
        'task', 'tache', 'condition', 'examen', 'session', 'metric', 'mesure', 'joint', 'articulation', 'dof'}), 1, 'last');
    if isempty(k), c{j} = canon(h{j}); else, c{j} = cp{k}; end
end
h = matlab.lang.makeUniqueStrings(h);
end

function C = sansVides(C)
if isempty(C), return; end
C = C(~all(cellfun(@vide, C), 2), :);
end

function c = canon(h)
% en-tête sans accents, espaces ni tirets, en minuscules (Numéro -> numero)
c = lower(regexprep(h, '[\s_\-°]', ''));
c = regexprep(c, '[éèêë]', 'e'); c = regexprep(c, '[àâä]', 'a'); c = regexprep(c, '[îï]', 'i');
c = regexprep(c, '[ôö]', 'o'); c = regexprep(c, '[ûùü]', 'u'); c = regexprep(c, 'ç', 'c');
end

function C = recopier(C, h, idCols, idCan)
for nomCol = idCols(ismember(idCan, {'numero', 'patientid', 'id', 'idcinesiologie'}))
    j = find(strcmp(h, nomCol{1}), 1);
    if isempty(j), continue; end
    for i = 2:size(C, 1)
        if vide(C{i, j}) && ~vide(C{i-1, j}), C{i, j} = C{i-1, j}; end
    end
end
end

function k = cleCellules(C, h, cols)
k = strings(size(C, 1), 1);
for j = 1:numel(cols)
    t = textes(C(:, strcmp(h, cols{j})));
    if j == 1, k = t; else, k = k + "|" + t; end
end
end

function k = occurrences(k)
[u, ~, g] = unique(k);
if numel(u) == numel(k), return; end
n = zeros(numel(u), 1); o = zeros(numel(k), 1);
for i = 1:numel(k), n(g(i)) = n(g(i)) + 1; o(i) = n(g(i)); end
r = o > 1;
k(r) = k(r) + compose(" #%d", o(r));
end

function [ok, ecart] = egalCellules(vR, vD, Opts)
n = numel(vR); ok = true(n, 1); ecart = NaN(n, 1);
for i = 1:n
    a = vR{i}; b = vD{i};
    if vide(a) && vide(b), continue; end
    if isnum(a) && isnum(b)
        a = double(a); b = double(b);
        ecart(i) = abs(b - a);
        ok(i) = ecart(i) <= Opts.TolAbs + Opts.TolRel * abs(a) || (isinf(a) && a == b);
    else
        ok(i) = strcmp(texte1(a), texte1(b));
    end
end
end

% =========================================================================
%  Registre (csv)
% =========================================================================
function [R, D, remarque] = lirePaire(Reference, Dossier, rel)
R = []; D = []; remarque = '';
fR = fullfile(Reference, rel); fD = fullfile(Dossier, rel);
if ~isfile(fR), remarque = 'absent de la référence'; return; end
if ~isfile(fD), remarque = 'absent du dossier'; return; end
R = lireCsv(fR); D = lireCsv(fD);
end

function T = lireCsv(f)
o = detectImportOptions(f, 'Delimiter', ',', 'Encoding', 'UTF-8', 'VariableNamingRule', 'preserve');
o = setvartype(o, o.VariableNames, 'string');
o = setvaropts(o, o.VariableNames, 'FillValue', "");
T = readtable(f, o);
end

function [R, D] = reduire(R, D, numeros)
if isempty(numeros), return; end
R = R(ismember(str2double(R.numero), numeros), :);
D = D(ismember(str2double(D.numero), numeros), :);
end

function [R, D, remarque] = exclure(R, D, sources)
remarque = '';
ex = intersect(sources, unique([R.source; D.source]));
if isempty(ex), return; end
R = R(~ismember(R.source, ex), :); D = D(~ismember(D.source, ex), :);
remarque = ['sources exclues : ', char(strjoin(string(ex), ' ')), ' ; '];
end

function k = cle(T, cols)
k = T.(cols{1});
for j = 2:numel(cols), k = k + "|" + T.(cols{j}); end
end

function [ok, ecart] = egal(vR, vD, Opts)
nR = str2double(vR); nD = str2double(vD);
num = ~isnan(nR) & ~isnan(nD);
ok = vR == vD;
ecart = NaN(size(vR));
ecart(num) = abs(nD(num) - nR(num));
ok(num) = ecart(num) <= Opts.TolAbs + Opts.TolRel * abs(nR(num)) | nR(num) == nD(num);
end

function [ok, ecart] = egalNum(YR, YD, Opts)
ecart = abs(YD - YR);
ok = ecart <= Opts.TolAbs + Opts.TolRel * abs(YR) | (isnan(YR) & isnan(YD)) | YR == YD;
end

% =========================================================================
%  Accumulation des écarts et du résumé
% =========================================================================
function [Acc, nMq, nTr] = manquants(Acc, fichier, feuille, kR, kD)
mq = kR(~ismember(kR, kD)); tr = kD(~ismember(kD, kR));
nMq = numel(mq); nTr = numel(tr);
Acc = ajouterEcarts(Acc, fichier, feuille, mq, repmat("(ligne manquante dans le dossier)", nMq, 1), NaN, ...
    repmat("", nMq, 1), repmat("", nMq, 1), NaN(nMq, 1), true(nMq, 1));
Acc = ajouterEcarts(Acc, fichier, feuille, tr, repmat("(ligne en trop dans le dossier)", nTr, 1), NaN, ...
    repmat("", nTr, 1), repmat("", nTr, 1), NaN(nTr, 1), true(nTr, 1));
end

function Acc = ajouterEcarts(Acc, fichier, feuille, k, champ, point, vR, vD, ecart, garder, iChamp)
% iChamp : indice de la ligne de champ pour chaque écart (courbes : un champ
% par courbe, plusieurs points hors tolérance)
idx = find(garder(:));
if isempty(idx), return; end
place = Acc.Max - sum(cellfun(@height, Acc.Ecarts));
Acc.nEcarts = Acc.nEcarts + numel(idx);
if place <= 0, return; end
idx = idx(1:min(numel(idx), place));
if nargin >= 11, champ = champ(iChamp(idx)); else, champ = champ(idx); end
if isscalar(point), point = repmat(point, numel(idx), 1); else, point = point(idx); end
Acc.Ecarts{end+1} = table(repmat(string(fichier), numel(idx), 1), repmat(string(feuille), numel(idx), 1), ...
    string(k(idx)), string(champ(:)), point(:), versTexte(vR(idx)), versTexte(vD(idx)), ecart(idx), ...
    'VariableNames', {'Fichier', 'Feuille', 'Cle', 'Champ', 'Point', 'Reference', 'Valeur', 'Ecart'});
end

function Acc = resume(Acc, fichier, feuille, nComp, nEc, nMq, nTr, ecarts, remarque)
ecarts = ecarts(~isnan(ecarts));
if isempty(ecarts), m = NaN; else, m = max(ecarts); end
remarque = regexprep(char(remarque), '\s*;\s*$', '');
Acc.Resume{end+1} = {string(fichier), string(feuille), nComp, nEc, nMq, nTr, m, string(remarque)};
end

% =========================================================================
%  Utilitaires
% =========================================================================
function Opts = defaut(Opts, champ, valeur)
if ~isfield(Opts, champ), Opts.(champ) = valeur; end
end

function t = versTexte(v)
if isnumeric(v), t = compose("%.10g", v(:)); t(isnan(v(:))) = "";
else, t = string(v(:)); end
end

function t = textes(c)
t = strings(numel(c), 1);
for i = 1:numel(c), t(i) = string(texte1(c{i})); end
end

function t = texteCellules(c)
t = textes(c);
end

function n = nombres(c)
n = NaN(numel(c), 1);
for i = 1:numel(c)
    if isnum(c{i}), n(i) = double(c{i}); else, n(i) = str2double(texte1(c{i})); end
end
end

function t = texte1(v)
if ismissing1(v), t = ''; return; end
if isnumeric(v) || islogical(v)
    if isnan(v), t = ''; else, t = sprintf('%.10g', v); end
elseif isdatetime(v)
    t = char(string(v, 'yyyy-MM-dd HH:mm:ss'));
else
    t = strtrim(char(string(v)));
end
end

function tf = isnum(v)
tf = (isnumeric(v) || islogical(v)) && isscalar(v) && ~isnan(double(v));
end

function tf = vide(v)
tf = ismissing1(v) || ((isnumeric(v) || islogical(v)) && isscalar(v) && isnan(double(v))) || ...
    ((ischar(v) || isstring(v)) && strlength(strtrim(string(v))) == 0);
end

function tf = ismissing1(v)
tf = isa(v, 'missing') || (isstring(v) && isscalar(v) && ismissing(v));
end
