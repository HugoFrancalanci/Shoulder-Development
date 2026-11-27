% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   November 2026
% -------------------------------------------------------------------------
% Description:   Chargement en bloc d'un fichier de la base (cycles.mat, .mat
%                complet d'une épaule ou partie de l'ancien stockage) : bien
%                plus rapide qu'un accès matfile indexé (coût fixe élevé par
%                accès partiel à un struct array imbriqué en -v7.3/HDF5).
% -------------------------------------------------------------------------
% Inputs  : File (char) fichier .mat contenant la variable Database
% Outputs : D (struct array) Database du fichier (une épaule en stockage par
%           projet) : Numero, PatientID, Side, PRE, POST
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function D = LoadShoulders(File)
S = load(File, 'Database');
D = S.Database;
end
