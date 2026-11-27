% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Tableau de la disponibilité des données (2 lignes d'en-tête :
%                groupe puis colonne, puis une ligne par épaule et examen,
%                Pre puis Post), commun à ExportDataAvailability.m
%                (DataAvailability_Summary.xlsx) et à ExportRegistre.m
%                (Registre\controles.csv, lu par le registre) : les deux
%                sorties ont ainsi exactement les mêmes colonnes et valeurs.
%                Code tiré d'ExportDataAvailability.m, sans changement.
% -------------------------------------------------------------------------
% Inputs  : DataAvail (struct array) sorties de ComputeDataAvailability, avec
%           Numero, ID, IDRedCap, Examen, Date (Numero et ID sur la
%           première ligne de chaque épaule seulement)
% Outputs : C      (cell) 2 lignes d'en-tête + une ligne par entrée
%           Layout (struct) idCols, groups, colorable, dataRows, mergeRows
%                  (mise en forme de l'Excel)
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function [C, Layout] = DataAvailabilityTable(DataAvail)

idCols = {'Numéro','ID Cinésiologie','ID RedCap','Examen','Date'};
idFields = {'Numero','ID','IDRedCap','Examen','Date'};

groups = { ...
    'Mouvements', {'Rcycle','Lcycle','Analytical 1','Analytical 2','Analytical 3','Analytical 4', ...
                   'Functional 1','Functional 2','Functional 3','Functional 4', ...
                   'Calibration 1','Calibration 2','Calibration 3','Calibration 4','Calibration 5','Calibration 6'}, ...
                  {'Rcycle','Lcycle','Analytic1','Analytic2','Analytic3','Analytic4', ...
                   'Functional1','Functional2','Functional3','Functional4', ...
                   'Calibration1','Calibration2','Calibration3','Calibration4','Calibration5','Calibration6'}, ...
                  true(1,16); ...
    'Posture', {'CV7','TV3','TV5','TV8','S1'}, {'C7','TV3','TV5','TV8','S1'}, true(1,5); ...
    'Cinématique', {'Nombre','Cluster S','Type (N)','Cluster A','Type (N)','F','Type (N)','Scapula','Humérus','Thorax','Fs'}, ...
                   {'Kin_Nombre','ClusterAC','ClusterAC_Type','ClusterA','ClusterA_Type','ClusterFA','ClusterFA_Type','Kin_Scapula','Kin_Humerus','Kin_Thorax','Kin_Fs'}, ...
                   logical([0 1 0 1 0 1 0 1 1 1 0]); ...
    'Electromyographie', {'Nombre', ...
                   'DELTA D','DELTA G','DELTM D','DELTM G','DELTP D','DELTP G', ...
                   'TRAPS D','TRAPS G','TRAPM D','TRAPM G','TRAPI D','TRAPI G', ...
                   'SERRA D','SERRA G','LATD D','LATD G','Fs'}, ...
                   {'EMG_Nombre', ...
                   'DELTA_R','DELTA_L','DELTM_R','DELTM_L','DELTP_R','DELTP_L', ...
                   'TRAPS_R','TRAPS_L','TRAPM_R','TRAPM_L','TRAPI_R','TRAPI_L', ...
                   'SERRA_R','SERRA_L','LATD_R','LATD_L','EMG_Fs'}, ...
                   logical([0 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 0]); ...
    'Puissance', {'Nombre','Force'}, {'Force_Nombre','Force'}, true(1,2); ...
    'Imagerie', {'Scapula','Humérus','Elbow','Landmarks'}, {'','','',''}, false(1,4); ...
    'Eligibilité', {'Posture','Cinématique','Electromyographie','Imagerie'}, {'','','',''}, false(1,4); ...
    'Notes', {'Reprocess .mat','Anonyme'}, {'',''}, false(1,2); ...
};

subLabels  = [idCols, groups{:,2}];
fieldNames = [idFields, groups{:,3}];
colorable  = [false(1,length(idCols)), groups{:,4}];
nCols = length(subLabels);

C = cell(2, nCols);
C(1, 1:length(idCols)) = idCols; % merged vertically further below via COM
col = length(idCols) + 1;
for ig = 1:size(groups,1)
    span = length(groups{ig,2});
    C(1, col) = groups(ig,1);
    C(2, col:col+span-1) = groups{ig,2};
    col = col + span;
end

mergeRows    = zeros(0, 2); % [PRE row, POST row] to merge
dataRows     = zeros(1, length(DataAvail)); % Excel row of each DataAvail entry
lastPreRow   = [];

for i = 1:length(DataAvail)
    d = DataAvail(i);
    isNewPatient = ~isempty(d.Numero);
    row = cell(1, nCols);
    for ic = 1:nCols
        fn = fieldNames{ic};
        if isempty(fn)
            row{ic} = '';
        else
            row{ic} = d.(fn);
        end
    end
    C(end+1, :) = row; %#ok<AGROW>
    dataRows(i) = size(C, 1);
    if isNewPatient
        lastPreRow = size(C, 1);
    elseif ~isempty(lastPreRow)
        mergeRows(end+1, :) = [lastPreRow, size(C, 1)]; %#ok<AGROW>
    end
end

Layout = struct('idCols', {idCols}, 'groups', {groups}, 'colorable', colorable, 'nCols', nCols, ...
    'dataRows', dataRows, 'mergeRows', mergeRows);
end
