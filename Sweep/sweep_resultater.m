%% SWEEP_RESULTATER  Tabel og oversigtsfigur fra sweep_raekkeafstand.
% Læser alle Resultater/sweep_*.mat for den valgte orientering og hældning.
% Uendelige rækker: hvert modul står bag et andet, så resultatet gælder for
% et "typisk" modul inde i anlægget. Konkrete anlæg: se anlaeg_energi.m.
% Figuren gemmes som PDF i Figurer/sweep/ (se indstillingerne).
orientering = 'landskab';
beta_p      = 35;
d_maks      = 5;          % [m] figurens x-akse skæres her (se sweep_analyse, figur 1)
gem_figur   = true;       % gem som PDF til rapporten
bredde      = 15;         % [cm] figurbredde (\textwidth)
vis_titel   = false;      % titel med orientering og hældning (står i figurteksten i rapporten)
 
rod   = fileparts(fileparts(mfilename('fullpath')));
filer = dir(fullfile(rod, 'Resultater', sprintf('sweep_%s_beta%g_*.mat', orientering, beta_p)));
if isempty(filer), error('Ingen resultater for %s, beta = %g.', orientering, beta_p); end
R = load(fullfile(filer(1).folder, filer(1).name));
for i = 2:numel(filer)
    R(i) = load(fullfile(filer(i).folder, filer(i).name));
end
 
ref = R([R.reference]);
if numel(ref) ~= 1, error('Forventer præcis én referencekørsel, fandt %d.', numel(ref)); end
R = R(~[R.reference]);
[~, i] = sort([R.d]);  R = R(i);
 
%% Nøgletal pr. rækkeafstand
d        = [R.d].';
W        = [R.W].';
E        = [R.E_kWh].';                              % ét skygget modul [kWh/år]
H        = arrayfun(@(r) mean(r.H_celle), R).';      % middel over cellerne [kWh/m^2]
tab      = 100*(1 - E/ref.E_kWh);                    % elektrisk tab mod uskygget [%]
tab_H    = 100*(1 - H/mean(ref.H_celle));            % tab i indstråling alene [%]
E_jord   = E./(d.*W);                                % pr. jordareal [kWh/m^2/år]
E_modul  = E./[R.A_modul].';                         % pr. modulareal [kWh/m^2/år]
E_modul0 = ref.E_kWh/ref.A_modul;                    % uskygget reference pr. modulareal
n_fejl   = [R.n_fejl].';
 
T = table(d, [R.GCR].', E, tab, tab_H, tab - tab_H, E_jord, E_modul, n_fejl, ...
    'VariableNames', {'d_m', 'GCR', 'E_kWh', 'Tab_pct', 'Tab_indstr_pct', ...
    'Mismatch_pct', 'E_jord_kWh_m2', 'E_modul_kWh_m2', 'Fejl'});
fprintf('\n%s, beta = %g°. Reference (ingen skygge): %.1f kWh/år = %.1f kWh/m^2 modul\n', ...
    orientering, beta_p, ref.E_kWh, E_modul0);
disp(T)
if any(n_fejl), warning('pv_maks fejlede i nogle skridt (kolonnen Fejl). Se pv_fejl i filerne.'); end
 
[E_maks, i_maks] = max(E_jord);
fprintf('Største energi pr. jordareal: %.1f kWh/(m^2 jord · år) ved d = %.2f m (GCR = %.2f).\n', ...
    E_maks, d(i_maks), R(i_maks).GCR);
 
%% Figur: tab, energi pr. jordareal og energi pr. modulareal mod d
farve = [0 0.447 0.741; 0.850 0.325 0.098];          % cellemodel, indstråling
graa  = [0.45 0.45 0.45];
v     = d <= d_maks + 1e-9;                          % punkter inden for x-aksen
lw    = 1.2;  ms = 4;
 
fig = figure('Name', 'Sweep af rækkeafstand', 'Color', 'w');
tl = tiledlayout(3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
if vis_titel, title(tl, sprintf('%s, \\beta = %g°', orientering, beta_p)); end
 
% (a) tab
ax(1) = nexttile;
plot(d(v), tab(v), '-o', 'Color', farve(1, :), 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms); hold on
plot(d(v), tab_H(v), '--s', 'Color', farve(2, :), 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms);
ylabel('Tab [%]');
legend('Elektrisk (cellemodel)', 'Indstråling alene', 'Location', 'northeast');
 
% (b) energi pr. jordareal
ax(2) = nexttile;
h1 = plot(d(v), E_jord(v), '-o', 'Color', farve(1, :), 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms);
hold on
hm = plot(d(i_maks), E_maks, 'o', 'Color', farve(1, :), 'MarkerFaceColor', farve(1, :), 'MarkerSize', ms + 2);
ylabel({'Energi pr. jordareal', '[kWh/(m^2 · år)]'});
ylim([0, 1.3*E_maks]);
legend([h1 hm], 'Cellemodel', kt(sprintf('Maks. %.0f kWh/(m^2 · år) ved d = %.2f m', E_maks, d(i_maks))), ...
    'Location', 'northeast');
 
% (c) energi pr. modulareal med tydelig uskygget reference
ax(3) = nexttile;
hr = yline(E_modul0, '--', 'Color', 'k', 'LineWidth', 1.5); hold on
h1 = plot(d(v), E_modul(v), '-o', 'Color', farve(1, :), 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms);
ylabel({'Energi pr. modulareal', '[kWh/(m^2 · år)]'});
xlabel('Rækkeafstand d [m]');
ylim([floor(min(E_modul(v))/20)*20, ceil(1.04*E_modul0/10)*10]);
legend([h1 hr], 'Cellemodel', kt(sprintf('Uskygget (%.0f kWh/(m^2 · år))', E_modul0)), 'Location', 'southeast');
 
set(ax, 'XLim', [1 d_maks], 'Box', 'on', 'FontSize', 10);
grid(ax, 'on');
linkaxes(ax, 'x');
komma(ax);
 
if gem_figur
    mappe = fullfile(rod, 'Figurer', 'sweep');
    if ~exist(mappe, 'dir'), mkdir(mappe); end
    fig.Units = 'centimeters';  fig.Position(3:4) = [bredde 16];
    exportgraphics(fig, fullfile(mappe, 'sweep_oversigt.pdf'), 'ContentType', 'vector');
end
 
%% Hjælpefunktioner
function s = kt(s)
%KT  Decimalkomma i tekst.
s = regexprep(s, '(\d)\.(\d)', '$1,$2');
end
 
function komma(ax)
%KOMMA  Decimalkomma på aksernes tal. Kaldes til sidst, når grænserne er sat.
for a = ax(:).'
    for navn = {'XAxis', 'YAxis'}
        A = a.(navn{1});
        for j = 1:numel(A)
            % Lås tick-værdierne først. Ellers vælger MATLAB nye ticks, når
            % figuren skifter størrelse (fx i exportgraphics), mens de låste
            % tekster bliver stående, og tallene på aksen passer ikke længere.
            A(j).TickValues = A(j).TickValues;
            A(j).TickLabels = strrep(A(j).TickLabels, '.', ',');
        end
    end
end
end
 