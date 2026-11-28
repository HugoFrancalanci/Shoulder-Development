% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Retire les noms des .mat d'épaule déjà écrits d'un projet
%                (.mat complet et cycles.mat de Patients\<n°>_<ID>_<côté>\),
%                sur place (AnonymiseShoulder.m) : décision du 28.11.2026,
%                aucun .mat ne garde le nom, le prénom ni la date de
%                naissance, le fichier du tuteur et le registre font le lien
%                avec le patient. Depuis cette date la section 1 de
%                MAIN_MULTI.m écrit directement des .mat anonymes ; cet outil
%                sert aux .mat écrits avant. Chaque fichier est écrit à côté
%                puis remplace l'original (pas de fichier à moitié écrit).
%                Un .mat déjà anonyme est laissé tel quel. etat.json de
%                l'épaule note la date (champ anonyme). Les cycles.mat
%                changent : l'étape 2 recalcule ces épaules au run suivant.
% -------------------------------------------------------------------------
% Inputs  : ProjectFolder (char) dossier du projet (Projets_epaule\COHORTE)
% Outputs : R (table) dossier, fichier, statut ('anonymisé', 'déjà
%           anonyme', 'erreur : ...'), remplacements, restes
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function R = AnonymiseShoulderFiles(ProjectFolder)

d = dir(fullfile(ProjectFolder, 'Patients', '*_*_*'));
d = d([d.isdir]);
lignes = cell(0, 5);
t0 = tic;
for i = 1:numel(d)
    dossier = fullfile(d(i).folder, d(i).name);
    f = dir(fullfile(dossier, '*.mat'));
    f = f(~ismember({f.name}, {'valeurs.mat'}));
    for k = 1:numel(f)
        chemin = fullfile(dossier, f(k).name);
        try
            S = load(chemin);
            if ~aDesNoms(S)
                lignes(end + 1, :) = {d(i).name, f(k).name, 'déjà anonyme', 0, 0}; %#ok<AGROW>
                continue;
            end
            [S, n, restes] = AnonymiseShoulder(S);
            if restes > 0
                error('%d texte(s) gardent encore le nom après remplacement', restes);
            end
            temp = [chemin, '.anonyme.tmp'];
            save(temp, '-struct', 'S', '-v7.3', '-nocompression');
            movefile(temp, chemin, 'f');
            lignes(end + 1, :) = {d(i).name, f(k).name, 'anonymisé', n, restes}; %#ok<AGROW>
        catch e
            lignes(end + 1, :) = {d(i).name, f(k).name, ['erreur : ', e.message], NaN, NaN}; %#ok<AGROW>
        end
    end
    % etat.json : date de l'anonymisation, lue par le registre avant de
    % copier les .mat dans une archive (aucune copie sans ce champ)
    ok = ~isempty(lignes) && all(~startsWith(lignes(strcmp(lignes(:, 1), d(i).name), 3), 'erreur'));
    if ok && isfile(fullfile(dossier, 'etat.json'))
        E = ShoulderState('lire', dossier);
        E.anonyme = char(datetime('now', 'Format', 'yyyy-MM-dd''T''HH:mm:ss'));
        ShoulderState('ecrire', dossier, E);
    end
    if mod(i, 20) == 0
        fprintf('  %d / %d épaules (%.1f min)\n', i, numel(d), toc(t0) / 60);
    end
end
R = cell2table(lignes, 'VariableNames', {'dossier', 'fichier', 'statut', 'remplacements', 'restes'});
fprintf('Anonymisation : %d fichiers anonymisés, %d déjà anonymes, %d erreurs (%.1f min)\n', ...
    sum(strcmp(R.statut, 'anonymisé')), sum(strcmp(R.statut, 'déjà anonyme')), ...
    sum(startsWith(R.statut, 'erreur')), toc(t0) / 60);
end

% =========================================================================
function oui = aDesNoms(S)
% Vrai si une séance garde un nom, un prénom ou la date de naissance
oui = false;
if ~isfield(S, 'Database'), return; end
plein = @(P, f) isfield(P, f) && ~isempty(strtrim(char(string(P.(f)))));
for i = 1:numel(S.Database)
    for c = {'PRE', 'POST'}
        if isfield(S.Database(i), c{1}) && isstruct(S.Database(i).(c{1})) && isfield(S.Database(i).(c{1}), 'Patient') ...
                && isstruct(S.Database(i).(c{1}).Patient)
            P = S.Database(i).(c{1}).Patient;
            if plein(P, 'lastname') || plein(P, 'firstname') || isfield(P, 'dob')
                oui = true; return;
            end
        end
    end
end
end
