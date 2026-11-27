% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Concatène les parties de deux groupes d'épaules (sorties de
%                Modules.<Famille>.epaule), dans l'ordre : mêmes lignes, même
%                ordre des lignes et des champs que l'ancienne boucle sur
%                toute la base. Champs d'une partie :
%                  - struct array (lignes) : union des champs, chaque champ
%                    absent d'une partie y vaut [] (comme une ligne de struct
%                    array créée avant l'apparition du champ), ordre des
%                    champs = ordre de première apparition ;
%                  - cell (courbes) : concaténation ;
%                  - nEpaules : somme.
% -------------------------------------------------------------------------
% Inputs  : A, B (struct) parties ; A = [] pour commencer
% Outputs : A (struct) A puis B
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function A = MergeParts(A, B)
if isempty(A), A = B; return; end
if isempty(B), return; end
champs = fieldnames(B);
for i = 1:numel(champs)
    f = champs{i};
    if ~isfield(A, f), A.(f) = B.(f); continue; end
    a = A.(f); b = B.(f);
    if strcmp(f, 'nEpaules')
        A.(f) = a + b;
    elseif iscell(a) || iscell(b)
        A.(f) = [a, b];
    else
        A.(f) = appendRows(a, b);
    end
end
end

% Lignes de b après celles de a (struct arrays 1xN, ou [] avant la première ligne)
function a = appendRows(a, b)
if ~isstruct(b) && isempty(b), return; end
if ~isstruct(a) && isempty(a), a = b; return; end
fa = fieldnames(a); fb = fieldnames(b);
tous = [fa; fb(~ismember(fb, fa))];
a = ajouterChamps(a, tous);
b = ajouterChamps(b, tous);
b = orderfields(b, tous);
a = orderfields(a, tous);
if isempty(a), a = b; elseif ~isempty(b), a = [a, b]; end
end

function s = ajouterChamps(s, tous)
manque = tous(~ismember(tous, fieldnames(s)));
if isempty(manque), return; end
if isempty(s)
    noms = [fieldnames(s); manque];
    s = repmat(cell2struct(cell(numel(noms), 1), noms, 1), 0, 0);
else
    for i = 1:numel(manque), [s.(manque{i})] = deal([]); end
end
end
