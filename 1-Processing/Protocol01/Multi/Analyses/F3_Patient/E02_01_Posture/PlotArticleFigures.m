% Author     :   H. Francalanci
%                Biomechanics and Translational Research in Surgery Group
%                University of Geneva
% Date       :   October 2026
% -------------------------------------------------------------------------
% Description:   Figures de résultats de l'article posture (JSES), textes
%                en anglais sans tiret, unités en deg comme le manuscrit,
%                vrais signes moins. Flexion = ANALYTIC1, abduction =
%                ANALYTIC2. Toutes les comparaisons portent sur
%                l'AMPLITUDE (max moins min sur le cycle ; colonnes _ROM_
%                de la feuille 'Cinematique', le terme ROM n'est plus
%                utilisé dans les figures). Numérotation du manuscrit
%                (10.12.2026, les Figures 1 et 2 sont les illustrations
%                des méthodes, faites dans Inkscape) :
%                  Figure 3 (H1) : comparaison appariée PRE / POST
%                        (15.12.2026, demande des tuteurs) : boîtes PRE et
%                        POST reliées épaule par épaule, différence médiane
%                        POST - PRE [IC 95 % bootstrap] et p de Wilcoxon
%                        (rangs signés) au-dessus de chaque paire ; A
%                        amplitude HG, B amplitude du thorax (flexion /
%                        extension, inclinaison latérale), C part du thorax
%                        dans l'amplitude HG (amplitude du thorax /
%                        amplitude HG x 100, indicatif) ; flexion et
%                        abduction ; tableaux Share (médiane et IC 95 % par
%                        groupe) et Paired dans la console (pas d'Excel)
%                  Figure 4 (H1) : contribution du thorax à l'amplitude HG
%                        à épaule égale : régression HG ~ HT + thorax
%                        flexion / extension + thorax inclinaison latérale ;
%                        régression partielle de la composante principale
%                        de la tâche, coefficient et IC 95 % en légende
%                        (p dans le texte) ; A flexion, B abduction ;
%                        tableau dans la console
%                  Figure 5 (H2) : matrices posture PRE x amplitude HG
%                        des modèles M0 à M3 de AdjustedPostureModels, en
%                        2 x 2 (format de la Fig. 4 de Moissenet et al.,
%                        15.12.2026) : M0 non ajusté, M1 + amplitude HG PRE
%                        de la même tâche (POST seulement, NA en PRE), M2 +
%                        âge, genre, IMC, M3 + douleur PRE de la tâche ;
%                        lignes = inclinaison thoracique debout et
%                        orientation scapulothoracique au repos
%                        (protraction, rotation médiale, bascule antérieure,
%                        début de l'essai assis ANALYTIC2) ; colonnes =
%                        flexion et abduction, PRE et POST ; case = pente B
%                        (deg/deg, couleur, échelle commune) et r de Pearson
%                        (M0) ou partiel ; étoiles = p de Holm sur les
%                        associations de chaque modèle (16, 8 pour M1 ;
%                        * < 0.05, ** < 0.01) ; tableau dans la console.
%                        Sautée avec un avertissement si Data_posture n'a
%                        pas encore les colonnes scapulothoraciques
%                        (registre)
%                  Figure 6 (H3) : matrices posture PRE x rythme
%                        scapulohuméral (SHR de Robert-Lachaine en montée,
%                        moyenne de la courbe GH / ST entre 30 et 90 deg de
%                        HT, source SHR du registre) des modèles M0 à M3
%                        de AdjustedPostureModels, comme la Figure 5 (M1 =
%                        amplitude HG PRE, POST seulement, 15.12.2026) ;
%                        mêmes lignes et colonnes ; épaules
%                        dont la courbe va jusqu'à 90 deg de HT dans la
%                        tâche et l'examen de la colonne
%                        (HT_fin_montee_30_90 >= 87 deg, à une image du
%                        cycle près ; SHR = 0 exclu) ; régression de
%                        ln(SHR) sur la posture, case = variation du SHR en
%                        % par degré de posture, 100 (exp(B) - 1), et r de
%                        Pearson (M0) ou partiel ; Holm sur les
%                        associations de chaque modèle (16, 8 pour M1),
%                        séparé de la Figure 5 ; n sous chaque colonne
%                Hors article (dossier Sources\Other, pour les
%                présentations) : amplitude du thorax PRE et POST,
%                amplitude du thorax x amplitude HG, inclinaison debout PRE
%                x amplitude HG (un fichier PRE et un fichier POST).
%                Format : Arial 8 pt, PRE rouge et POST bleu (contraste
%                lisible par les daltoniens), 17 cm de large pour les
%                figures à deux panneaux. Export : « Figure N.png » à
%                1000 dpi (minimum JSES pour les graphiques) dans
%                OutputFolder, rendu par Inkscape à partir du SVG (600 dpi
%                par MATLAB si Inkscape est absent), PDF vectoriel et SVG
%                dans OutputFolder\Sources. Les fichiers existants du même
%                nom sont remplacés (jamais les *_inkscape.svg).
% -------------------------------------------------------------------------
% Inputs  : DataFile      (char) chemin vers Data_posture.xlsx
%           OutputFolder  (char) dossier des figures (créé si absent)
% Outputs : Info          (struct array) une ligne par figure et groupe :
%                         fichier, tâche, n, moyenne, r, p, pente
%           Share         (struct array) part du thorax (Figure 3) :
%                         médiane, IC 95 %, Q1, Q3, % > 25 %
%           Decomp        (struct array) décomposition (Figure 4) : R²,
%                         ΔR², coefficients, IC 95 %, p
%           Matrix        (table) modèles M0 à M3 (Figure 5, sortie de
%                         AdjustedPostureModels) : modèle, posture, tâche,
%                         groupe, n, B, IC 95 %, r, p, p de Holm, p de
%                         Holm HC3
%           MatrixSHR     (table) modèles M0 à M3 (Figure 6, sortie
%                         de AdjustedPostureModels) : modèle, posture,
%                         tâche, groupe, n, variation du SHR en % par degré
%                         avec IC 95 %, r, p, p de Holm, p de Holm HC3
%           Paired        (struct array) comparaison appariée (Figure 3,
%                         et SHR des épaules analysées avant et après) :
%                         variable, tâche, composante, n, médianes PRE et
%                         POST, différence médiane POST - PRE avec IC 95 %,
%                         p de Wilcoxon
% -------------------------------------------------------------------------
% Dependencies : PostureUtils, AdjustedPostureModels
% -------------------------------------------------------------------------
% This work is licensed under the Creative Commons Attribution -
% NonCommercial 4.0 International License. To view a copy of this license,
% visit http://creativecommons.org/licenses/by-nc/4.0/ or send a letter to
% Creative Commons, PO Box 1866, Mountain View, CA 94042, USA.
% -------------------------------------------------------------------------

function [Info, Share, Decomp, Matrix, MatrixSHR, Paired] = PlotArticleFigures(DataFile, OutputFolder)

srcFolder   = fullfile(OutputFolder, 'Sources');   % PDF et SVG des figures de l'article
otherFolder = fullfile(srcFolder, 'Other');        % figures hors article (présentations)
for f = {OutputFolder, srcFolder, otherFolder}
    if ~isfolder(f{1}), mkdir(f{1}); end
end
U = PostureUtils;
D = U.defs();

% Style
S.col  = [0.80 0.10 0.15; 0.00 0.45 0.70];   % PRE rouge, POST bleu (01.12.2026)
S.font = 'Arial'; S.size = 8;
S.grp  = {'PRE', 'POST'};

P     = U.readSheet(DataFile, 'Posture');
numP  = U.getCol(P, 'Numero');
K     = U.readSheet(DataFile, 'Cinematique');      % amplitudes (max moins min)
stand = U.getCol(P, 'Inclinaison_thoracique_Pre_Calibration3');

Info = struct('File', {}, 'Figure', {}, 'Task', {}, 'Group', {}, 'n', {}, 'Mean', {}, 'r', {}, 'p', {}, 'Slope', {});
Share = struct('Task', {}, 'Component', {}, 'Group', {}, 'n', {}, 'Median', {}, 'CI95_low', {}, 'CI95_high', {}, ...
    'Q1', {}, 'Q3', {}, 'Pct_gt25', {});
Decomp = struct('Task', {}, 'Group', {}, 'n', {}, 'R2_shoulder', {}, 'R2_shoulder_thorax', {}, 'dR2', {}, ...
    'b_shoulder', {}, 'b_FlexExt', {}, 'b_FlexExt_CI95_low', {}, 'b_FlexExt_CI95_high', {}, 'p_FlexExt', {}, ...
    'b_Lat', {}, 'b_Lat_CI95_low', {}, 'b_Lat_CI95_high', {}, 'p_Lat', {});
sag = cell(1, 2); lat = sag; hg = sag; ht = sag;
ampTask = cell(numel(D.task), 3);   % amplitudes HG, thorax flexion / extension, inclinaison latérale (Figure 3)

% Figure à deux panneaux (A flexion, B abduction)
figContrib = newFig(S, 17, 7.5);
tlContrib  = tiledlayout(figContrib, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

for td = D.task
    it  = find(strcmp({D.task.key}, td.key));                 % 1 = flexion (A), 2 = abduction (B)
    nom = [upper(td.label(1)), td.label(2:end)];
    col = @(name, g) U.alignCol(K, sprintf('%s_ROM_%s%s', td.key, name, D.grpSuffix{g}), numP);
    for g = 1:2
        sag{g} = col('Thoracique', g);           % flexion / extension du thorax
        lat{g} = col('ThoraciqueLateral', g);    % inclinaison latérale du thorax
        hg{g}  = col('Humerogravitaire', g);
        ht{g}  = col('Humerothoracique', g);     % épaule (composante de la décomposition)
    end
    % Composante principale du thorax pour la tâche
    if strcmp(td.label, 'flexion')
        thx = sag; thxLabel = 'Thoracic flexion and extension amplitude (deg)';
    else
        thx = lat; thxLabel = 'Thoracic lateral tilt amplitude (deg)';
    end
    hgLabel = sprintf('HG elevation amplitude, %s (deg)', td.label);
    vars = {sag, lat}; varName = {'Flexion and extension', 'Lateral tilt'};
    ampTask(it, :) = {hg, sag, lat};

    % ---------- Hors article : amplitude du thorax, PRE et POST ----------
    fig = newFig(S, 8.5, 7);
    ax = axes('Parent', fig); hold(ax, 'on');
    rng(1);
    for iv = 1:2
        for g = 1:2
            y = vars{iv}{g}; y = y(~isnan(y));
            x0 = iv + (g - 1.5) * 0.36;
            scatter(ax, x0 + (rand(size(y)) - 0.5) * 0.22, y, 8, S.col(g, :), 'filled', 'MarkerFaceAlpha', 0.35, ...
                'HandleVisibility', 'off');
            errorbar(ax, x0, mean(y), std(y), 'o', 'Color', S.col(g, :) * 0.6, 'MarkerFaceColor', S.col(g, :), ...
                'MarkerSize', 5, 'LineWidth', 1.2, 'CapSize', 6, 'HandleVisibility', 'off');
            Info(end + 1) = row(['ThoracicAmplitude_' td.label], varName{iv}, td.label, S.grp{g}, numel(y), ...
                NaN, NaN, NaN, mean(y)); %#ok<AGROW>
        end
    end
    legendGroups(ax, S);
    set(ax, 'XTick', 1:2, 'XTickLabel', varName, 'XLim', [0.4 2.6]);
    ylim(ax, [0, ax.YLim(2)]);
    ylabel(ax, sprintf('Thoracic amplitude, %s (deg)', td.label));
    styleAxes(ax, S);
    exportOther(fig, otherFolder, ['ThoracicAmplitude_' td.label]);

    % ---------- Part du thorax dans l'amplitude HG, PRE et POST (texte 3.1) ----------
    % Amplitude du thorax / amplitude HG x 100, par épaule (indicatif : le
    % maximum du thorax ne tombe pas forcément au même instant que celui du
    % bras). Médiane et IC 95 % (bootstrap, 2000 tirages) ; figure appariée
    % après la boucle (Figure 3C).
    for iv = 1:2
        for g = 1:2
            sh = 100 * vars{iv}{g} ./ hg{g};
            sh(~(hg{g} > 0)) = NaN;
            y = sh(~isnan(sh));
            q = quartiles(y);
            [m, lo, hi] = U.bootMedianCI(y, 2000);
            Share(end + 1) = struct('Task', td.label, 'Component', varName{iv}, 'Group', S.grp{g}, 'n', numel(y), ...
                'Median', m, 'CI95_low', lo, 'CI95_high', hi, 'Q1', q(1), 'Q3', q(2), ...
                'Pct_gt25', 100 * mean(y > 25)); %#ok<AGROW>
        end
    end

    % ---------- Hors article : amplitude du thorax x amplitude HG ----------
    fig = newFig(S, 8.5, 7.5);
    ax = axes('Parent', fig); hold(ax, 'on');
    txt = cell(1, 2);
    for g = 1:2
        [n, r, p, b] = scatterFit(ax, thx{g}, hg{g}, S.col(g, :), U);
        txt{g} = signeMoins(sprintf('%s: r = %.2f, %s', S.grp{g}, r, fmtPen(p)));
        Info(end + 1) = row(['ThoracicAmplitude_vs_HG_' td.label], 'Thoracic amplitude x HG', td.label, ...
            S.grp{g}, n, r, p, b, NaN); %#ok<AGROW>
    end
    legendGroups(ax, S, txt);
    xlabel(ax, thxLabel); ylabel(ax, hgLabel);
    styleAxes(ax, S);
    exportOther(fig, otherFolder, ['ThoracicAmplitude_vs_HG_' td.label]);

    % ---------- Figure 4 : contribution du thorax à l'amplitude HG, à épaule égale ----------
    % Décomposition HG ~ HT (épaule) + thorax flexion / extension + thorax
    % inclinaison latérale, par groupe. Figure de régression partielle
    % (added variable plot) pour la composante principale de la tâche :
    % résidus de HG et du thorax après ajustement sur HT et l'autre
    % composante ; la pente est le coefficient du thorax dans le modèle
    % complet (degrés d'élévation HG par degré de thorax, à épaule égale).
    % Tableau dans la console : R² épaule seule, R² complet, coefficients.
    ax = nexttile(tlContrib, it); hold(ax, 'on');
    txt = cell(1, 2);
    iMain = 1 + strcmp(td.label, 'abduction');          % 1 = flexion / extension, 2 = inclinaison latérale
    for g = 1:2
        X = [ht{g}(:), sag{g}(:), lat{g}(:)];
        [b, ~, pb, lo, hi, R2, n] = U.olsFit(hg{g}, X);
        [~, ~, ~, ~, ~, R2s] = U.olsFit(hg{g}, ht{g}(:));
        Decomp(end + 1) = struct('Task', td.label, 'Group', S.grp{g}, 'n', n, 'R2_shoulder', R2s, ...
            'R2_shoulder_thorax', R2, 'dR2', R2 - R2s, 'b_shoulder', b(1), ...
            'b_FlexExt', b(2), 'b_FlexExt_CI95_low', lo(2), 'b_FlexExt_CI95_high', hi(2), 'p_FlexExt', pb(2), ...
            'b_Lat', b(3), 'b_Lat_CI95_low', lo(3), 'b_Lat_CI95_high', hi(3), 'p_Lat', pb(3)); %#ok<AGROW>
        % Régression partielle de la composante principale
        others = X(:, setdiff(1:3, iMain + 1));
        v  = ~isnan(hg{g}(:)) & all(~isnan(X), 2);
        Z  = [ones(sum(v), 1), others(v, :)];
        ry = hg{g}(v)'; ry = ry - Z * (Z \ ry);
        rx = X(v, iMain + 1); rx = rx - Z * (Z \ rx);
        scatter(ax, rx, ry, 10, S.col(g, :), 'filled', 'MarkerFaceAlpha', 0.45, 'HandleVisibility', 'off');
        xx = [min(rx) max(rx)];
        plot(ax, xx, b(iMain + 1) * xx, '-', 'Color', S.col(g, :) * 0.75, 'LineWidth', 1.5, 'HandleVisibility', 'off');
        txt{g} = signeMoins(sprintf('%s, %.2f deg/deg [%.2f; %.2f]', S.grp{g}, b(iMain + 1), lo(iMain + 1), hi(iMain + 1)));
        Info(end + 1) = row('Figure 4', 'Thoracic contribution', td.label, S.grp{g}, n, NaN, pb(iMain + 1), ...
            b(iMain + 1), NaN); %#ok<AGROW>
    end
    legendGroups(ax, S, txt);
    xlabel(ax, strrep(thxLabel, ' (deg)', ', adjusted (deg)'));
    ylabel(ax, 'HG elevation amplitude, adjusted (deg)');
    panelTitle(ax, S, it, nom);
    styleAxes(ax, S);

    % ---------- Hors article : inclinaison debout PRE x amplitude HG, PRE et POST ----------
    grpLabel = {'Preoperative', 'Postoperative'};
    for g = 1:2
        fig = newFig(S, 8.5, 7.5);
        ax = axes('Parent', fig); hold(ax, 'on');
        [n, r, p, b] = scatterFit(ax, stand, hg{g}, S.col(g, :), U);
        text(ax, 0.97, 0.97, signeMoins(sprintf('n = %d\nr = %.2f, %s\nslope = %.2f deg/deg', n, r, fmtPen(p), b)), ...
            'Units', 'normalized', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'top', ...
            'FontName', S.font, 'FontSize', S.size);
        nomFig = sprintf('Inclination_vs_HG_%s_%s', S.grp{g}, td.label);
        Info(end + 1) = row(nomFig, 'Standing inclination x HG', td.label, S.grp{g}, n, r, p, b, NaN); %#ok<AGROW>
        xlabel(ax, 'Preoperative standing thoracic inclination (deg)');
        ylabel(ax, sprintf('%s %s', grpLabel{g}, hgLabel));
        styleAxes(ax, S);
        exportOther(fig, otherFolder, nomFig);
    end
end
exportArticle(figContrib, OutputFolder, srcFolder, 'Figure 4');

% ---------- Figure 3 : amplitudes et part du thorax, PRE et POST appariés ----------
% Épaules ayant la valeur avant et après l'opération. Boîtes PRE et POST
% (médiane, Q1 à Q3, moustaches jusqu'à 1.5 écart interquartile) reliées
% épaule par épaule ; au-dessus de chaque paire, différence médiane POST -
% PRE [IC 95 % bootstrap, 2000 tirages] et p du test des rangs signés de
% Wilcoxon. A amplitude HG, B amplitude du thorax (flexion / extension et
% inclinaison latérale), C part du thorax dans l'amplitude HG (indicatif,
% axe borné à 100 %, rapports au-delà comptés en haut). Table Paired dans la
% console, avec le SHR des épaules analysées avant et après (non tracé).
SHRFinMin = 87;   % même seuil que AdjustedPostureModels (Figure 6)
Paired = struct('Variable', {}, 'Task', {}, 'Component', {}, 'n', {}, 'Median_PRE', {}, 'Median_POST', {}, ...
    'Median_diff', {}, 'CI95_low', {}, 'CI95_high', {}, 'p_Wilcoxon', {});
taskName = cellfun(@(t) [upper(t(1)), t(2:end)], {D.task.label}, 'UniformOutput', false);
compName = {'Flexion and\newlineextension', 'Lateral\newlinetilt'};
pairs = struct('ax', {}, 'x', {}, 'v', {}, 'var', {}, 'task', {}, 'comp', {});   % v = {PRE, POST}
for it = 1:numel(D.task)
    [hgT, sagT, latT] = ampTask{it, :};
    pairs(end + 1) = struct('ax', 1, 'x', it, 'v', {hgT}, 'var', 'HG elevation amplitude', ...
        'task', D.task(it).label, 'comp', ''); %#ok<AGROW>
    thx = {sagT, latT};
    for iv = 1:2
        xc = iv + 2.5 * (it - 1);                      % flexion : 1 et 2, abduction : 3.5 et 4.5
        comp = strrep(compName{iv}, '\newline', ' ');
        pairs(end + 1) = struct('ax', 2, 'x', xc, 'v', thx(iv), 'var', 'Thoracic amplitude', ...
            'task', D.task(it).label, 'comp', comp); %#ok<AGROW>
        sh = {shareOf(thx{iv}{1}, hgT{1}), shareOf(thx{iv}{2}, hgT{2})};
        pairs(end + 1) = struct('ax', 3, 'x', xc, 'v', {sh}, 'var', 'Thoracic share', ...
            'task', D.task(it).label, 'comp', comp); %#ok<AGROW>
    end
end
W = 9.3; H = 4.4; yB = 1.55; yT = yB + H + 3.3;   % cm ; A et B en haut, C en bas à droite
pos = [1.45 yT 4.1 H; 7.45 yT W H; 7.45 yB W H];
figPaired = newFig(S, 17, yT + H + 1.95);
axs = gobjects(1, 3);
for a = 1:3
    axs(a) = axes(figPaired, 'Units', 'centimeters', 'Position', pos(a, :)); hold(axs(a), 'on');
end
yMax = [180, 50, 100];
for q = 1:numel(pairs)
    pr = pairs(q); ax = axs(pr.ax);
    pre = pr.v{1}(:); post = pr.v{2}(:);
    ok = ~isnan(pre) & ~isnan(post) & isfinite(pre) & isfinite(post);
    d = post(ok) - pre(ok);
    [md, lo, hi] = U.bootMedianCI(d, 2000);
    p = U.wilcoxonSigned(d);
    Paired(end + 1) = struct('Variable', pr.var, 'Task', pr.task, 'Component', pr.comp, 'n', nnz(ok), ...
        'Median_PRE', median(pre(ok)), 'Median_POST', median(post(ok)), 'Median_diff', md, ...
        'CI95_low', lo, 'CI95_high', hi, 'p_Wilcoxon', p); %#ok<AGROW>
    drawPaired(ax, S, pr.x, pre(ok), post(ok), yMax(pr.ax));
    text(ax, pr.x, yMax(pr.ax) * 1.03, signeMoins({sprintf('%s %+.1f', char(916), md), ...
        sprintf('[%.1f; %.1f]', lo, hi), fmtPen(p)}), 'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'bottom', 'FontSize', S.size - 1, 'Clipping', 'off');
end
% SHR des épaules analysées avant et après (texte 3.3, non tracé)
for td = D.task
    shr = cell(1, 2);
    for g = 1:2
        shr{g} = U.alignCol(K, sprintf('%s_SHR_montee%s', td.key, D.grpSuffix{g}), numP);
        fin = U.alignCol(K, sprintf('%s_SHR_fin%s', td.key, D.grpSuffix{g}), numP);
        shr{g}(~(fin >= SHRFinMin & shr{g} > 0)) = NaN;
    end
    ok = ~isnan(shr{1}) & ~isnan(shr{2});
    d = shr{2}(ok) - shr{1}(ok);
    [md, lo, hi] = U.bootMedianCI(d, 2000);
    Paired(end + 1) = struct('Variable', 'SHR', 'Task', td.label, 'Component', '', 'n', nnz(ok), ...
        'Median_PRE', median(shr{1}(ok)), 'Median_POST', median(shr{2}(ok)), 'Median_diff', md, ...
        'CI95_low', lo, 'CI95_high', hi, 'p_Wilcoxon', U.wilcoxonSigned(d)); %#ok<AGROW>
end
titles = {'HG elevation amplitude', 'Thoracic amplitude', 'Thoracic share of HG elevation amplitude'};
yLab = {'Amplitude (deg)', 'Amplitude (deg)', 'Share (%)'};
for a = 1:3
    ax = axs(a);
    if a == 1
        set(ax, 'XTick', 1:2, 'XTickLabel', taskName, 'XLim', [0.4 2.6], 'YTick', 0:30:180);
    else
        set(ax, 'XTick', [1 2 3.5 4.5], 'XTickLabel', [compName, compName], 'XLim', [0.4 5.1], ...
            'TickLabelInterpreter', 'tex');
        for it = 1:2
            text(ax, 1.5 + 2.5 * (it - 1), -0.25 * yMax(a), taskName{it}, 'HorizontalAlignment', 'center', ...
                'FontWeight', 'bold', 'Clipping', 'off');
        end
        plot(ax, [2.75 2.75], [0 yMax(a)], ':', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5, 'HandleVisibility', 'off');
    end
    ylim(ax, [0 yMax(a)]); ylabel(ax, yLab{a});
    title(ax, sprintf('\\bf%s\\rm   %s', char('A' + a - 1), titles{a}), 'FontWeight', 'normal', ...
        'FontSize', S.size + 1, 'Interpreter', 'tex', 'Units', 'normalized', 'Position', [0 1.3 0], ...
        'HorizontalAlignment', 'left');
    styleAxes(ax, S);
end
% Légende sous le panneau A
axL = axes(figPaired, 'Units', 'centimeters', 'Position', [1.45 yB 4.1 H], 'Visible', 'off'); hold(axL, 'on');
h = gobjects(1, 3); grpName = {'Before rTSA', 'After rTSA'};
for g = 1:2
    h(g) = patch(axL, NaN, NaN, S.col(g, :), 'FaceAlpha', 0.25, 'EdgeColor', S.col(g, :) * 0.8, ...
        'DisplayName', grpName{g});
end
h(3) = plot(axL, NaN, NaN, '-', 'Color', [0.55 0.55 0.55], 'DisplayName', 'Same shoulder');
legend(axL, h, 'Location', 'west', 'Box', 'off', 'FontSize', S.size);
exportArticle(figPaired, OutputFolder, srcFolder, 'Figure 3');

% ---------- Figures 5 et 6 : matrices posture PRE x amplitude HG et SHR ----------
% Format de la Fig. 4 de Moissenet et al. (15.12.2026) : une matrice par
% modèle de AdjustedPostureModels. Figure 5 (H2, amplitude HG) : M0 non
% ajusté (régression simple), M1 + amplitude HG PRE de la même tâche
% (colonnes POST seulement, NA en PRE), M2 + âge, genre, IMC, M3 + douleur
% PRE de la tâche. Figure 6 (H3, ln(SHR) sur les épaules dont la courbe va
% jusqu'à 90 deg de HT, voir AdjustedPostureModels) : mêmes modèles. Case =
% pente B (deg/deg) ou variation du SHR (% par degré), couleur sur une
% échelle commune aux matrices de la figure, et r de Pearson (M0) ou
% partiel ; étoiles = p de Holm sur les associations de chaque modèle.
% Échantillon commun aux modèles dans chaque colonne.
stCol = {'Inclinaison_thoracique_Pre_Calibration3', 'Protraction_scapulaire_Pre', ...
         'Rotation_mediale_scapulaire_Pre', 'Bascule_anterieure_scapulaire_Pre'};
stLabel = {'Standing thoracic inclination', 'Protraction', 'Medial rotation', 'Anterior tilt'};
Matrix = table(); MatrixSHR = table();
manque = stCol(~cellfun(@(c) U.hasCol(P, c), stCol));
if ~isempty(manque)
    warning('PlotArticleFigures:matrice', ['Figures 5 et 6 non tracées : colonnes absentes de Data_posture (%s). ', ...
        'Ajouter l''orientation scapulothoracique au registre puis regénérer Data_posture.'], strjoin(manque, ', '));
else
    [Matrix, MatrixSHR] = AdjustedPostureModels(DataFile);   % tables H2 et H3, affichées dans la console
end
colKey = strcat({D.task([1 2 1 2]).label}, '_', S.grp([1 1 2 2]));   % colonnes : flexion, abduction x PRE, POST
if ~isempty(Matrix)
    [B, R, Ph] = modelArrays(Matrix, 'B', {'M0', 'M1', 'M2', 'M3'}, stLabel, colKey);
    for q = find(strcmp(Matrix.Model, 'M0'))'
        Info(end + 1) = row('Figure 5', Matrix.Posture{q}, Matrix.Task{q}, Matrix.Group{q}, Matrix.n(q), ...
            Matrix.r(q), Matrix.p(q), Matrix.B(q), NaN); %#ok<AGROW>
    end
    fig = plotMatrixGrid(S, B, R, Ph, stLabel, struct('models', {{'M0', 'M1', 'M2', 'M3'}}, 'slots', 1:4, ...
        'titles', {{'Unadjusted', 'M0 + preoperative HG amplitude', 'M1 + age, sex, BMI', 'M2 + preoperative pain'}}, ...
        'title', 'HG elevation amplitude', 'cbLabel', 'Regression coefficient B (deg/deg)', 'fmt', 'B = %.1f%s', 'n', []));
    exportArticle(fig, OutputFolder, srcFolder, 'Figure 5');
end
if ~isempty(MatrixSHR)
    [B, R, Ph, N] = modelArrays(MatrixSHR, 'Change_pct', {'M0', 'M1', 'M2', 'M3'}, stLabel, colKey);
    for q = find(strcmp(MatrixSHR.Model, 'M0'))'
        Info(end + 1) = row('Figure 6', MatrixSHR.Posture{q}, MatrixSHR.Task{q}, MatrixSHR.Group{q}, MatrixSHR.n(q), ...
            MatrixSHR.r(q), MatrixSHR.p(q), MatrixSHR.Change_pct(q), NaN); %#ok<AGROW>
    end
    fig = plotMatrixGrid(S, B, R, Ph, stLabel, struct('models', {{'M0', 'M1', 'M2', 'M3'}}, 'slots', 1:4, ...
        'titles', {{'Unadjusted', 'M0 + preoperative HG amplitude', 'M1 + age, sex, BMI', 'M2 + preoperative pain'}}, ...
        'title', 'Scapulohumeral rhythm during arm raising', 'cbLabel', 'Change in SHR per degree (%)', ...
        'fmt', '%+.1f %%%s', 'n', N(1, :, 1)));
    exportArticle(fig, OutputFolder, srcFolder, 'Figure 6');
end
disp(['Figures de l''article écrites dans : ', OutputFolder]);
fprintf('\nPart du thorax dans l''amplitude HG (%%, médiane, IC 95 %% bootstrap, Q1, Q3, %% > 25 %%) :\n');
disp(struct2table(Share));
fprintf(['\nComparaison appariée PRE / POST (Figure 3, épaules ayant les deux valeurs ; SHR non tracé) : ', ...
         'médianes, différence médiane POST - PRE [IC 95 %% bootstrap], p de Wilcoxon (rangs signés) :\n']);
disp(struct2table(Paired));
fprintf(['\nDécomposition de l''amplitude HG : HG ~ épaule (HT) + thorax flexion / extension + thorax ', ...
         'inclinaison latérale (coefficients en degrés HG par degré, IC 95 %%) :\n']);
disp(struct2table(Decomp));
end

% =========================================================================
%  OUTILS DE FIGURE
% =========================================================================
% Part du thorax dans l'amplitude HG (%), NaN si l'amplitude HG est nulle
function s = shareOf(a, h)
s = 100 * a ./ h;
s(~(h > 0)) = NaN;
end

% Paire PRE / POST à l'abscisse x : lignes grises reliant chaque épaule,
% points, puis boîtes (médiane, Q1 à Q3, moustaches jusqu'à la dernière
% valeur à 1.5 écart interquartile, sans marqueur d'extrêmes, les points
% étant tous montrés). yMax : haut de l'axe (valeurs au-delà comptées)
function drawPaired(ax, S, x, pre, post, yMax)
dx = 0.2; w = 0.11;
xs = x + [-dx dx];
rs = RandStream('mt19937ar', 'Seed', 1);
xj = xs + (rand(rs, numel(pre), 2) - 0.5) * 0.08;   % léger décalage horizontal des points
patch(ax, 'XData', xj', 'YData', [pre(:)'; post(:)'], 'FaceColor', 'none', ...
    'EdgeColor', [0.35 0.35 0.35], 'EdgeAlpha', 0.12, 'LineWidth', 0.3, 'HandleVisibility', 'off');
vals = {pre, post};
for g = 1:2
    v = vals{g}(:);
    scatter(ax, xj(:, g), v, 4, S.col(g, :), 'filled', 'MarkerFaceAlpha', 0.3, ...
        'HandleVisibility', 'off');
    q = quartiles(v); m = median(v); iqr = q(2) - q(1);
    wl = min(v(v >= q(1) - 1.5 * iqr)); wh = max(v(v <= q(2) + 1.5 * iqr));
    c = S.col(g, :);
    plot(ax, [xs(g) xs(g)], [wl q(1)], '-', [xs(g) xs(g)], [q(2) min(wh, yMax)], '-', 'Color', c * 0.8, ...
        'LineWidth', 0.8, 'HandleVisibility', 'off');
    patch(ax, xs(g) + w * [-1 1 1 -1], [q(1) q(1) q(2) q(2)], c, 'FaceAlpha', 0.25, 'EdgeColor', c * 0.8, ...
        'LineWidth', 0.9, 'HandleVisibility', 'off');
    plot(ax, xs(g) + w * [-1 1], [m m], '-', 'Color', c * 0.6, 'LineWidth', 1.8, 'HandleVisibility', 'off');
    if any(v > yMax)
        text(ax, xs(g), yMax * 0.99, sprintf('%d > %d', sum(v > yMax), yMax), 'HorizontalAlignment', 'center', ...
            'VerticalAlignment', 'top', 'FontSize', S.size - 2);
    end
end
end

function fig = newFig(S, wCm, hCm)
fig = figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 wCm hCm]);
if exist('theme', 'file'), theme(fig, 'light'); end   % R2025a+ : thème sombre par défaut
set(fig, 'DefaultAxesFontName', S.font, 'DefaultAxesFontSize', S.size, ...
    'DefaultTextFontName', S.font, 'DefaultTextFontSize', S.size);
end

% Nuage + droite de régression ; renvoie n, Pearson r, p, pente
function [n, r, p, b] = scatterFit(ax, x, y, col, U)
v = ~isnan(x) & ~isnan(y);
x = x(v); y = y(v); n = numel(x);
[r, p] = U.pearsonP(x, y);
[b, a] = U.slopeTest(x, y);
scatter(ax, x, y, 10, col, 'filled', 'MarkerFaceAlpha', 0.45, 'HandleVisibility', 'off');
if ~isnan(b)
    xx = [min(x) max(x)];
    plot(ax, xx, a + b * xx, '-', 'Color', col * 0.75, 'LineWidth', 1.5, 'HandleVisibility', 'off');
end
end

% Légende PRE / POST (marqueurs pleins), libellés optionnels
function legendGroups(ax, S, labels)
if nargin < 3 || isempty(labels), labels = S.grp; end
h = gobjects(1, 2);
for g = 1:2
    h(g) = plot(ax, NaN, NaN, 'o', 'MarkerFaceColor', S.col(g, :), 'MarkerEdgeColor', 'none', ...
        'MarkerSize', 5, 'DisplayName', labels{g});
end
legend(ax, h, 'Location', 'best', 'Box', 'off');
end

% Titre du panneau aligné à gauche : lettre (A, B) en gras puis la tâche
function panelTitle(ax, S, it, nom)
title(ax, sprintf('\\bf%s\\rm   %s', char('A' + it - 1), nom), 'FontWeight', 'normal', ...
    'FontSize', S.size + 1, 'Interpreter', 'tex');
ax.TitleHorizontalAlignment = 'left';
end

% p sans tiret, format JSES (p exact, sinon p < 0.001)
function s = fmtPen(p)
if isnan(p), s = 'p = NA';
elseif p < 0.001, s = 'p < 0.001';
else, s = sprintf('p = %.3f', p);
end
end

% Vrai signe moins (U+2212) à la place du trait d'union
function s = signeMoins(s)
s = strrep(s, '-', char(8722));
end

function r = row(file, figName, task, grp, n, rr, p, b, m)
r = struct('File', file, 'Figure', figName, 'Task', task, 'Group', grp, 'n', n, 'Mean', m, 'r', rr, 'p', p, 'Slope', b);
end

% Quartiles Q1 / Q3 (interpolation linéaire, sans Statistics Toolbox)
function q = quartiles(v)
v = sort(v(~isnan(v)));
n = numel(v);
if n == 0, q = [NaN NaN]; return; end
if n == 1, q = [v v]; return; end
q = interp1(1:n, v, 1 + [0.25 0.75] * (n - 1));
end

% Mise en forme commune des axes, graduations figées avec un vrai signe
% moins (à appeler une fois les limites définitives)
function styleAxes(ax, S)
set(ax, 'Box', 'off', 'TickDir', 'out', 'LineWidth', 0.75, 'FontName', S.font, 'FontSize', S.size, ...
    'Color', 'w', 'XColor', 'k', 'YColor', 'k');
grid(ax, 'off');
for d = 'XY'
    if strcmp(ax.([d 'TickLabelMode']), 'auto') && isnumeric(ax.([d 'Tick']))
        ax.([d 'TickLabel']) = signeMoins(ax.([d 'TickLabel']));
    end
end
end

% Figure de l'article : PDF vectoriel et SVG dans Sources, PNG 1000 dpi
% dans le dossier des figures, puis fermeture. Le PNG est rendu par
% Inkscape à partir du SVG : au-delà d'environ 4096 pixels de large
% (17 cm à 1000 dpi), le rendu PNG de MATLAB efface des morceaux de texte
% (constaté sous R2026a, exportgraphics comme print). Sans Inkscape,
% PNG 600 dpi de MATLAB, avec un avertissement.
function exportArticle(fig, folder, srcFolder, name)
exportgraphics(fig, fullfile(srcFolder, [name '.pdf']), 'ContentType', 'vector');
svg = fullfile(srcFolder, [name '.svg']);
print(fig, svg, '-dsvg');
png = fullfile(folder, [name '.png']);
if isfile(png), delete(png); end
ink = fullfile(getenv('ProgramFiles'), 'Inkscape', 'bin', 'inkscape.exe');
ok = false;
if isfile(ink)
    cmd = sprintf(['"%s" "%s" --export-type=png --export-dpi=1000 --export-background=white ', ...
        '--export-background-opacity=1 --export-png-color-mode=RGB_8 --export-area-drawing ', ...
        '--export-filename="%s"'], ink, svg, png);
    [st, ~] = system(cmd);
    ok = st == 0 && isfile(png);
end
if ~ok
    warning('PlotArticleFigures:png', 'Inkscape introuvable ou en échec : %s.png exporté à 600 dpi par MATLAB.', name);
    exportgraphics(fig, png, 'Resolution', 600);
end
close(fig);
end

% Figure hors article : PDF (vectoriel), SVG et PNG 600 dpi, puis fermeture
function exportOther(fig, folder, name)
base = fullfile(folder, name);
exportgraphics(fig, [base '.pdf'], 'ContentType', 'vector');
exportgraphics(fig, [base '.png'], 'Resolution', 600);
print(fig, [base '.svg'], '-dsvg');
close(fig);
end

% Tableaux posture x colonne x modèle (B ou variation du SHR, r, p de Holm,
% n) d'une table de AdjustedPostureModels ; NaN = sans objet
function [B, R, Ph, N] = modelArrays(T, valCol, modeles, stLabel, colKey)
[B, R, Ph, N] = deal(NaN(numel(stLabel), numel(colKey), numel(modeles)));
for q = 1:height(T)
    m = find(strcmp(modeles, T.Model{q}));
    k = find(strcmp(stLabel, T.Posture{q}));
    c = find(strcmp(colKey, [T.Task{q} '_' T.Group{q}]));
    B(k, c, m) = T.(valCol)(q); R(k, c, m) = T.r(q); Ph(k, c, m) = T.p_Holm(q); N(k, c, m) = T.n(q);
end
end

% Figures 5 et 6 : matrices 4 x 4 en 2 x 2 (M0 et M1 en haut, M2 et M3 en
% bas) au format de la Fig. 4 de Moissenet et al. B, R, Ph : posture x
% colonne x modèle ; O.models et O.slots : nom et place (1 à 4) de chaque
% modèle (place sans modèle laissée vide) ; O.titles : titre de chaque
% matrice ; O.title : titre des colonnes, sous la rangée du bas ; O.cbLabel
% : légende de l'échelle (commune, une seule barre) ; O.fmt : format de la
% valeur ; O.n : n sous chaque colonne (vide = pas affiché). Lignes nommées
% à gauche (inclinaison sur deux lignes). 17 cm de large, cases de 1.5 cm :
% valeur en 7.5 pt
function fig = plotMatrixGrid(S, B, R, Ph, rowLabel, O)
W = 6.05; H = 4.0;                    % taille d'une matrice (cm)
dn = 0.35 * ~isempty(O.n);            % ligne des n sous les colonnes
x0 = [2.75, 2.75 + W + 0.3];          % bord gauche des colonnes de panneaux
y0 = 1.45 + dn; y0 = [y0 + H + 1.55 + dn, y0];   % bord bas des rangées (haut, bas)
fig = newFig(S, 17, y0(1) + H + 0.6);
L = ceil(max(abs(B(:))) * 10) / 10;
rowLabel = strrep(rowLabel, 'Standing thoracic inclination', 'Standing\newlineinclination');   % groupe « Thoracic » à gauche
xl = {'Flexion', 'Abduction', 'Flexion', 'Abduction'};
xg = 0.5 - 2.4 / (W / 4);             % groupes Thoracic / Scapulothoracic à 2.4 cm des cases
for q = 1:numel(O.slots)
    i = 1 + mod(O.slots(q) - 1, 2); j = 1 + floor((O.slots(q) - 1) / 2);
    ax = axes(fig, 'Units', 'centimeters', 'Position', [x0(i) y0(j) W H]);
    drawMatrixCells(ax, S, B(:, :, q), R(:, :, q), Ph(:, :, q), L, O.fmt, S.size - 0.5);
    set(ax, 'XTick', 1:4, 'XTickLabel', xl, 'YTick', 1:4, 'YTickLabel', {}, 'TickLength', [0 0], ...
        'Box', 'off', 'Layer', 'bottom', 'XColor', [0.15 0.15 0.15], 'YColor', [0.15 0.15 0.15], ...
        'FontName', S.font, 'FontSize', S.size, 'TickLabelInterpreter', 'tex', 'XTickLabelRotation', 0);
    if i == 1
        ax.YTickLabel = rowLabel;
        text(ax, xg, 1, 'Thoracic', 'Rotation', 90, 'HorizontalAlignment', 'center', 'FontWeight', 'bold');
        text(ax, xg, 3, 'Scapulothoracic', 'Rotation', 90, 'HorizontalAlignment', 'center', 'FontWeight', 'bold');
    end
    for c = 1:numel(O.n)   % n sous l'étiquette de chaque colonne
        text(ax, c, 5.12, sprintf('n = %d', O.n(c)), 'HorizontalAlignment', 'center', ...
            'Color', [0.35 0.35 0.35], 'FontSize', S.size - 1);
    end
    text(ax, 1.5, 5.22 + dn, 'Preoperative', 'HorizontalAlignment', 'center', 'FontWeight', 'bold');
    text(ax, 3.5, 5.22 + dn, 'Postoperative', 'HorizontalAlignment', 'center', 'FontWeight', 'bold');
    if j == 2
        text(ax, 2.5, 5.7 + dn, O.title, 'HorizontalAlignment', 'center', 'FontWeight', 'bold');
    end
    title(ax, sprintf('\\bf%s\\rm   %s', O.models{q}, O.titles{q}), 'FontWeight', 'normal', ...
        'FontSize', S.size + 1, 'Interpreter', 'tex');
    ax.TitleHorizontalAlignment = 'left';
end
cb = colorbar(ax, 'Units', 'centimeters', 'Position', [x0(2) + W + 0.35, y0(2), 0.3, y0(1) + H - y0(2)]);
cb.Label.String = O.cbLabel;
cb.Ticks = [-L -L/2 0 L/2 L]; cb.TickLabels = signeMoins(compose('%.1f', cb.Ticks)); cb.Box = 'off';
end

% Cases d'une matrice 4 x 4 dans ax : couleur = B (échelle symétrique
% [-L L], bleu-vert négatif, rouge positif), texte = B (format fmt, étoiles
% de Holm, taille fs) et r (taille S.size - 1) ; case NaN = sans objet
% (gris clair, NA) ; séparations blanches entre thorax / scapula et PRE /
% POST. Cases dessinées en surfaces vectorielles (pas d'image incrustée
% dans le PDF et le SVG), couleur prise dans l'échelle comme le ferait
% imagesc
function drawMatrixCells(ax, S, B, R, Ph, L, fmt, fs)
t = linspace(0, 1, 128)'; teal = [0.13 0.60 0.65]; red = [0.90 0.30 0.30];
cmap = [teal + (1 - teal) .* t; 1 - (1 - red) .* t(2:end)];
colormap(ax, cmap); clim(ax, [-L L]);
hold(ax, 'on');
m = size(cmap, 1);
for c = 1:size(B, 2)
    for k = 1:size(B, 1)
        if isnan(B(k, c))
            rgb = [0.93 0.93 0.93];
        else
            rgb = cmap(min(m, max(1, floor((B(k, c) + L) / (2 * L) * m) + 1)), :);
        end
        patch(ax, c + [-0.5 0.5 0.5 -0.5], k + [-0.5 -0.5 0.5 0.5], rgb, 'EdgeColor', rgb, 'LineWidth', 0.5);
    end
end
set(ax, 'YDir', 'reverse', 'XLim', [0.5 4.5], 'YLim', [0.5 4.5]);
for c = 1:size(B, 2)
    for k = 1:size(B, 1)
        if isnan(B(k, c))
            text(ax, c, k, 'NA', 'HorizontalAlignment', 'center', 'Color', [0.55 0.55 0.55], 'FontSize', fs);
            continue
        end
        st = ''; if Ph(k, c) < 0.01, st = '**'; elseif Ph(k, c) < 0.05, st = '*'; end
        tc = [0.15 0.15 0.15]; if abs(B(k, c)) / L > 0.65, tc = [1 1 1]; end
        text(ax, c, k - 0.15, signeMoins(sprintf(fmt, B(k, c), st)), 'HorizontalAlignment', 'center', ...
            'FontWeight', 'bold', 'Color', tc, 'FontSize', fs);
        text(ax, c, k + 0.2, signeMoins(sprintf('r = %.2f', R(k, c))), 'HorizontalAlignment', 'center', ...
            'Color', tc, 'FontSize', S.size - 1);
    end
end
plot(ax, [0.5 4.5], [1.5 1.5], 'w-', 'LineWidth', 3);
plot(ax, [2.5 2.5], [0.5 4.5], 'w-', 'LineWidth', 3);
end
