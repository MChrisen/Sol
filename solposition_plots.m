%% SOLPOSITION_PLOTS  Figurer der viser og verificerer solar_position1
%
%  Scriptet kalder solar_position1 (samme funktion som Simulink bruger) og
%  laver rapportfigurer til afsnittet om solposition:
%
%    Fig. 1  Deklination over året: Spencer (udtrukket af modellens output),
%            Cooper og en uafhængig reference (NOAA/Meeus) + afvigelse
%    Fig. 2  Tidsligning over året: modellen (fra tidspunktet for sand
%            middag) mod reference + afvigelse i minutter
%    Fig. 3  Solhøjde og solazimut over døgnet ved jævndøgn og solhverv
%    Fig. 4  Solbanediagram for den 21. i månederne med timekurver (analemma)
%    Fig. 5  Solhøjde ved sand middag over året mod 90 - phi + delta
%    Fig. 6  Afvigelse i solhøjde og azimut over hele året (10 min opløsning)
%    Tabel   Model og NOAA-reference mod NREL SPA (pvlib) for 10 tidspunkter
%
%  Referencen (NOAA's solberegner, baseret på Meeus) er implementeret som
%  lokal funktion nederst og deler ingen formler med solar_position1. Den er
%  selv tjekket mod NREL SPA (pvlib 0.16.1, geometrisk solhøjde uden
%  refraktion) i tabellen sidst i scriptet.
%
%  Konventioner som i projektets kode: tid t i sekunder fra 1/1-2025 kl. 00
%  UTC, gamma_s fra nord med uret (Ø = 90, S = 180, V = 270), ingen refraktion.
%  Alle tider er UTC (dansk normaltid = UTC+1, sommertid = UTC+2).

clear; close all; clc;
addpath(fullfile(fileparts(mfilename('fullpath')), '..'));   % solar_position1 ligger i roden

%% Indstillinger
lat = 57.05;            % [grader] skal matche solar_position1
lon = 9.92;             % [grader] øst positiv, skal matche solar_position1
aar = 2025;             % solar_position1 regner fra 1/1-2025 00:00 UTC
eps_jord = 23.45;       % jordaksens hældning brugt i Coopers formel

gem_figurer = true;
figurmappe  = fullfile(fileparts(mfilename('fullpath')), 'solposition');
if gem_figurer && ~exist(figurmappe, 'dir'), mkdir(figurmappe); end

set(groot, 'defaultAxesFontSize', 10, 'defaultLineLineWidth', 1.2, ...
    'defaultAxesXGrid', 'on', 'defaultAxesYGrid', 'on');

farve = [0.00 0.45 0.74;    % blå     modellen
         0.85 0.33 0.10;    % orange  reference / Cooper
         0.47 0.67 0.19;    % grøn
         0.49 0.18 0.56];   % lilla

dag   = (1:365)';                         % dagnummer, 1. januar = 1
t_dag = @(m, d) (datenum(aar, m, d) - datenum(aar, 1, 1))*86400;  % [s] kl. 00 UTC
jd0   = 2460676.5;                        % juliansk dato for 1/1-2025 00:00 UTC
jd    = @(t) jd0 + t/86400;

% Markante dage i 2025 (dagnummer)
n_fj = 79;  n_sh = 172;  n_ej = 265;  n_vh = 355;   % 20/3, 21/6, 22/9, 21/12

%% Sand middag for hver dag ud fra modellens output
% Sand middag er det tidspunkt hvor gamma_s passerer 180 grader. Tidspunktet
% findes ved lineær interpolation på et 1-minuts gitter mellem 10 og 12:30 UTC.
offs = 10*3600 : 60 : 12.5*3600;                  % [s] efter midnat
T    = (dag - 1)*86400 + offs;                    % 365 x N tidspunkter
[~, G] = solar_position1(T(:)');
G    = reshape(G, size(T));

t_middag = nan(365, 1);
for k = 1:365
    i = find(G(k, 1:end-1) < 180 & G(k, 2:end) >= 180, 1);
    f = (180 - G(k, i))/(G(k, i+1) - G(k, i));
    t_middag(k) = T(k, i) + f*60;
end
[a_middag, g_middag] = solar_position1(t_middag');
a_middag = a_middag(:);  g_middag = g_middag(:);

t_middag_h = mod(t_middag, 86400)/3600;           % [h UTC]
delta_mod  = a_middag - 90 + lat;                 % alpha = 90 - phi + delta ved middag
Et_mod     = 60*(12 - lon/15 - t_middag_h);       % [min] fra t_sol = 12 ved middag

% Reference evalueret på samme tidspunkter
[~, ~, delta_ref, Et_ref] = noaa_solpos(jd(t_middag), lat, lon);
delta_cooper = -eps_jord*cosd(360/365*(dag + 10));

fprintf('Kontrol: max |gamma_s - 180| ved fundet middag = %.2e grader\n', ...
    max(abs(g_middag - 180)));

%% Fig. 1  Deklination over året
fig1 = figure('Name', 'Deklination', 'Units', 'centimeters', 'Position', [2 2 16 11]);
subplot(3, 1, [1 2]); hold on;
plot(dag, delta_ref,    '-',  'Color', [0 0 0], 'LineWidth', 2.2);
plot(dag, delta_mod,    '-',  'Color', farve(1,:));
plot(dag, delta_cooper, '--', 'Color', farve(2,:));
for n = [n_fj n_sh n_ej n_vh], xline_(n); end
yline_(0); yline_(eps_jord); yline_(-eps_jord);
ylabel('\delta [°]'); xlim([1 365]); ylim([-26 26]);
legend({'Reference (NOAA)', 'Spencer (solar\_position1)', 'Cooper'}, ...
    'Location', 'south');
set(gca, 'XTickLabel', []);

subplot(3, 1, 3); hold on;
plot(dag, delta_mod - delta_ref,    '-',  'Color', farve(1,:));
plot(dag, delta_cooper - delta_ref, '--', 'Color', farve(2,:));
yline_(0);
xlabel('Dag i året, n'); ylabel('\Delta\delta [°]'); xlim([1 365]);
gem(fig1, figurmappe, 'sp_deklination', gem_figurer);

fprintf('\nDeklination mod reference:\n');
fprintf('  Spencer: max |afv.| = %.3f°\n', max(abs(delta_mod - delta_ref)));
fprintf('  Cooper : max |afv.| = %.3f°\n', max(abs(delta_cooper - delta_ref)));

%% Fig. 2  Tidsligning over året
fig2 = figure('Name', 'Tidsligning', 'Units', 'centimeters', 'Position', [2 2 16 11]);
subplot(3, 1, [1 2]); hold on;
plot(dag, Et_ref, '-', 'Color', [0 0 0], 'LineWidth', 2.2);
plot(dag, Et_mod, '-', 'Color', farve(1,:));
yline_(0);
ylabel('E_t [min]'); xlim([1 365]);
legend({'Reference (NOAA)', 'Spencer (solar\_position1)'}, 'Location', 'northwest');
set(gca, 'XTickLabel', []);

% Klokkeslæt for sand middag på højre akse som tekst
[~, imin] = min(t_middag_h);  [~, imax] = max(t_middag_h);
text(dag(imin), Et_mod(imin), sprintf('  middag %s UTC', hhmm(t_middag_h(imin))), ...
    'VerticalAlignment', 'top', 'FontSize', 8);
text(dag(imax), Et_mod(imax), sprintf('  middag %s UTC', hhmm(t_middag_h(imax))), ...
    'VerticalAlignment', 'bottom', 'FontSize', 8);

subplot(3, 1, 3); hold on;
plot(dag, Et_mod - Et_ref, '-', 'Color', farve(1,:));
yline_(0);
xlabel('Dag i året, n'); ylabel('\DeltaE_t [min]'); xlim([1 365]);
gem(fig2, figurmappe, 'sp_tidsligning', gem_figurer);

fprintf('\nTidsligning mod reference: max |afv.| = %.2f min (%.0f s)\n', ...
    max(abs(Et_mod - Et_ref)), 60*max(abs(Et_mod - Et_ref)));
fprintf('Sand middag i Aalborg: tidligst %s UTC (dag %d), senest %s UTC (dag %d)\n', ...
    hhmm(t_middag_h(imin)), imin, hhmm(t_middag_h(imax)), imax);

%% Fig. 3  Solhøjde og azimut over døgnet
dage3  = [n_vh n_fj n_sh];
navne3 = {'21. dec. (vintersolhverv)', '20. mar. (jævndøgn)', '21. jun. (sommersolhverv)'};
farve3 = farve([1 3 2], :);
h      = 0:1/60:24;                 % [h UTC], 1 min opløsning
h_ref  = 0:1:24;                    % referencepunkter hver time

fig3 = figure('Name', 'Døgnforløb', 'Units', 'centimeters', 'Position', [2 2 16 13]);
for k = 1:3
    t  = (dage3(k) - 1)*86400 + h*3600;
    tr = (dage3(k) - 1)*86400 + h_ref*3600;
    [a, g]   = solar_position1(t);
    [ar, gr] = noaa_solpos(jd(tr), lat, lon);
    g(a < 0) = NaN;  gr(ar < 0) = NaN;

    subplot(2, 1, 1); hold on;
    plot(h, a, '-', 'Color', farve3(k,:));
    plot(h_ref, ar, 'o', 'Color', farve3(k,:), 'MarkerSize', 4);

    subplot(2, 1, 2); hold on;
    pg(k) = plot(h, g, '-', 'Color', farve3(k,:)); %#ok<SAGROW>
    plot(h_ref, gr, 'o', 'Color', farve3(k,:), 'MarkerSize', 4);
end
subplot(2, 1, 1);
yline_(0);
ylabel('\alpha_s [°]'); xlim([0 24]); ylim([-60 60]); set(gca, 'XTick', 0:2:24);
subplot(2, 1, 2);
xlim([0 24]); yline_(90); yline_(180); yline_(270);
pr = plot(NaN, NaN, 'ko', 'MarkerSize', 4);
legend([pg pr], [navne3, {'Reference (NOAA), hver time'}], 'Location', 'southeast', ...
    'FontSize', 8);
xlabel('Tid [UTC]'); ylabel('\gamma_s [°]');
xlim([0 24]); ylim([0 360]); set(gca, 'XTick', 0:2:24, 'YTick', 0:45:360);
gem(fig3, figurmappe, 'sp_doegnforloeb', gem_figurer);

%% Fig. 4  Solbanediagram
maaneder = [12 1 2 3 4 5 6];
navne4   = {'21/12', '21/1 og 21/11', '21/2 og 21/10', '21/3 og 21/9', ...
            '21/4 og 21/8', '21/5 og 21/7', '21/6'};
cm = parula_(numel(maaneder));
h4 = 0:1/60:24;

fig4 = figure('Name', 'Solbane', 'Units', 'centimeters', 'Position', [2 2 16 10]);
hold on;
% Timekurver (analemma): samme UTC-klokkeslæt alle årets dage
for ht = 3:20
    [a, g] = solar_position1((dag' - 1)*86400 + ht*3600);
    a(a < 0) = NaN;
    plot(g, a, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.6);
    [amax, i] = max(a);
    if ~isnan(amax)
        text(g(i), amax + 1.5, sprintf('%d', ht), 'FontSize', 7, ...
            'HorizontalAlignment', 'center', 'Color', [0.35 0.35 0.35]);
    end
end
% Daglige solbaner
for k = 1:numel(maaneder)
    [a, g] = solar_position1(t_dag(maaneder(k), 21) + h4*3600);
    a(a < 0) = NaN;
    pb(k) = plot(g, a, '-', 'Color', cm(k,:), 'LineWidth', 1.6); %#ok<SAGROW>
end
xlabel('\gamma_s [°]  (Ø = 90°, S = 180°, V = 270°)'); ylabel('\alpha_s [°]');
xlim([30 330]); ylim([0 62]); set(gca, 'XTick', 30:30:330);
legend(pb, navne4, 'Location', 'eastoutside');
title('Grå: timekurver i UTC', 'FontWeight', 'normal', 'FontSize', 8);
gem(fig4, figurmappe, 'sp_solbane', gem_figurer);

%% Fig. 5  Solhøjde ved sand middag over året
[a_ref_m] = noaa_solpos(jd(t_middag), lat, lon);
fig5 = figure('Name', 'Middagshøjde', 'Units', 'centimeters', 'Position', [2 2 16 8]);
hold on;
plot(dag, a_middag, '-', 'Color', farve(1,:), 'LineWidth', 2);
plot(dag(1:14:end), a_ref_m(1:14:end), 'ko', 'MarkerSize', 4);
yline_(90 - lat + eps_jord); yline_(90 - lat); yline_(90 - lat - eps_jord);
text(240, 90 - lat + eps_jord, sprintf('90° - \\phi + \\epsilon = %.1f°', 90 - lat + eps_jord), ...
    'VerticalAlignment', 'bottom', 'FontSize', 8);
text(130, 90 - lat, sprintf('90° - \\phi = %.1f°', 90 - lat), ...
    'VerticalAlignment', 'bottom', 'FontSize', 8);
text(240, 90 - lat - eps_jord, sprintf('90° - \\phi - \\epsilon = %.1f°', 90 - lat - eps_jord), ...
    'VerticalAlignment', 'bottom', 'FontSize', 8);
xlabel('Dag i året, n'); ylabel('\alpha_{s,middag} [°]');
xlim([1 365]); ylim([0 65]);
legend({'solar\_position1', 'Reference (NOAA)'}, 'Location', 'northwest');
gem(fig5, figurmappe, 'sp_middagshoejde', gem_figurer);

fprintf('\nSolhøjde ved sand middag: min %.2f° (dag %d), max %.2f° (dag %d)\n', ...
    min(a_middag), find(a_middag == min(a_middag), 1), ...
    max(a_middag), find(a_middag == max(a_middag), 1));

%% Fig. 6  Afvigelse over hele året (10 min opløsning)
dt   = 600;
t    = 0:dt:(365*86400 - dt);
[a, g]   = solar_position1(t);
[ar, gr] = noaa_solpos(jd(t), lat, lon);
da = a - ar;
dg = mod(g - gr + 180, 360) - 180;
oppe = ar > 0;
da(~oppe) = NaN;  dg(~oppe) = NaN;

nt = 86400/dt;
DA = reshape(da, nt, 365);  DG = reshape(dg, nt, 365);
hh = (0:nt-1)*dt/3600;

fig6 = figure('Name', 'Afvigelse år', 'Units', 'centimeters', 'Position', [2 2 16 12]);
subplot(2, 1, 1);
imagesc(dag, hh, DA, 'AlphaData', double(~isnan(DA))); axis xy;
cb = colorbar; ylabel(cb, '\Delta\alpha_s [°]');
caxis_sym(DA);
ylabel('Tid [UTC]'); set(gca, 'XTickLabel', [], 'YTick', 0:4:24); ylim([0 24]);
subplot(2, 1, 2);
imagesc(dag, hh, DG, 'AlphaData', double(~isnan(DG))); axis xy;
cb = colorbar; ylabel(cb, '\Delta\gamma_s [°]');
caxis_sym(DG);
xlabel('Dag i året, n'); ylabel('Tid [UTC]'); set(gca, 'YTick', 0:4:24); ylim([0 24]);
colormap(blaa_roed(255));
gem(fig6, figurmappe, 'sp_afvigelse_aar', gem_figurer);

fprintf('\nModel mod reference, hele året, sol over horisonten (%d tidspunkter):\n', sum(oppe));
fprintf('  Solhøjde : max |afv.| = %.3f°, RMS = %.3f°\n', ...
    max(abs(da(oppe))), sqrt(mean(da(oppe).^2)));
fprintf('  Azimut   : max |afv.| = %.3f°, RMS = %.3f°\n', ...
    max(abs(dg(oppe))), sqrt(mean(dg(oppe).^2)));

%% Tabel  Kontrol mod NREL SPA (pvlib 0.16.1)
% pvlib.solarposition.spa_python(..., 57.05, 9.92), geometrisk 'elevation'
% (uden refraktion) og 'azimuth' (fra nord med uret).
%        mm dd hh mi   alpha_SPA   gamma_SPA
spa = [  1 15 10  0     9.6658   158.8104
         3 20 11 20    32.9649   177.7089
         5  1  5  0    10.3384    78.0538
         6 21  6  0    24.5726    84.3407
         6 21 11 15    56.3614   177.0300
         6 21 18 30    10.8542   296.6606
         8 10 14  0    39.2267   230.9267
         9 22  8  0    21.3807   126.7500
        11  5 13 30    11.0200   215.6764
        12 21 11 15     9.5060   179.1887];

ts = (datenum(aar, spa(:,1), spa(:,2), spa(:,3), spa(:,4), 0) - datenum(aar, 1, 1))*86400;
[am, gm] = solar_position1(ts');
[an, gn] = noaa_solpos(jd(ts'), lat, lon);
am = am(:); gm = gm(:); an = an(:); gn = gn(:);

fprintf('\nKontrol mod NREL SPA (pvlib), geometrisk solhøjde:\n');
fprintf('%-12s %8s %8s %8s %8s | %8s %8s %8s %8s\n', 'Tid (UTC)', ...
    'a_SPA', 'a_mod', 'Da_mod', 'Da_NOAA', 'g_SPA', 'g_mod', 'Dg_mod', 'Dg_NOAA');
for k = 1:size(spa, 1)
    fprintf('%02d/%02d %02d:%02d  %8.3f %8.3f %8.3f %8.3f | %8.3f %8.3f %8.3f %8.3f\n', ...
        spa(k,2), spa(k,1), spa(k,3), spa(k,4), ...
        spa(k,5), am(k), am(k) - spa(k,5), an(k) - spa(k,5), ...
        spa(k,6), gm(k), gm(k) - spa(k,6), gn(k) - spa(k,6));
end

% Samme tabel i LaTeX-format til rapporten
fprintf('\n%% LaTeX-tabel (booktabs)\n');
fprintf('\\begin{tabular}{lrrrrrr}\n\\toprule\n');
fprintf('Tid (UTC) & $\\alpha_{s,\\mathrm{SPA}}$ & $\\alpha_s$ & $\\Delta\\alpha_s$ & $\\gamma_{s,\\mathrm{SPA}}$ & $\\gamma_s$ & $\\Delta\\gamma_s$ \\\\\n\\midrule\n');
for k = 1:size(spa, 1)
    linje = sprintf('%.2f & %.2f & %.2f & %.2f & %.2f & %.2f', spa(k,5), am(k), ...
        am(k) - spa(k,5), spa(k,6), gm(k), gm(k) - spa(k,6));
    fprintf('%d/%d %02d:%02d & %s \\\\\n', spa(k,2), spa(k,1), spa(k,3), spa(k,4), ...
        strrep(linje, '.', '{,}'));      % dansk decimalkomma
end
fprintf('\\bottomrule\n\\end{tabular}\n');

%% ------------------------------------------------------------------------
%  Lokale funktioner
%  ------------------------------------------------------------------------
function [alpha, gamma, delta, Et] = noaa_solpos(jd, lat, lon)
%NOAA_SOLPOS  Uafhængig reference: NOAA's solberegner (Meeus, Astronomical
%   Algorithms). jd er juliansk dato i UTC. Giver geometrisk solhøjde og
%   azimut fra nord med uret [grader], deklination [grader] og tidsligning [min].
JC  = (jd - 2451545)/36525;                                    % julianske århundreder
L0  = mod(280.46646 + JC.*(36000.76983 + JC*0.0003032), 360);  % middellængde
M   = 357.52911 + JC.*(35999.05029 - 0.0001537*JC);            % middelanomali
e   = 0.016708634 - JC.*(0.000042037 + 0.0000001267*JC);       % excentricitet
C   = sind(M).*(1.914602 - JC.*(0.004817 + 0.000014*JC)) ...
    + sind(2*M).*(0.019993 - 0.000101*JC) + sind(3*M)*0.000289; % centrumsligning
Om  = 125.04 - 1934.136*JC;
lam = L0 + C - 0.00569 - 0.00478*sind(Om);                     % tilsyneladende længde
eps0 = 23 + (26 + (21.448 - JC.*(46.815 + JC.*(0.00059 - JC*0.001813)))/60)/60;
epsc = eps0 + 0.00256*cosd(Om);                                % korrigeret skævhed
delta = asind(sind(epsc).*sind(lam));
y   = tand(epsc/2).^2;
Et  = 4*rad2deg(y.*sind(2*L0) - 2*e.*sind(M) + 4*e.*y.*sind(M).*cosd(2*L0) ...
    - 0.5*y.^2.*sind(4*L0) - 1.25*e.^2.*sind(2*M));            % [min]
utc_min = mod(jd - 0.5, 1)*1440;
tst = mod(utc_min + Et + 4*lon, 1440);                          % sand soltid [min]
ha  = tst/4 - 180;                                              % timevinkel [grader]
cz  = sind(lat).*sind(delta) + cosd(lat).*cosd(delta).*cosd(ha);
zen = acosd(min(max(cz, -1), 1));
alpha = 90 - zen;
ca  = (sind(lat).*cosd(zen) - sind(delta))./(cosd(lat).*sind(zen));
A   = acosd(min(max(ca, -1), 1));
gamma = mod(540 - A, 360);
gamma(ha > 0) = mod(A(ha > 0) + 180, 360);
end

function gem(fig, mappe, navn, gem_figurer)
% Gemmer som vektor-PDF (exportgraphics fra R2020a, ellers print)
if ~gem_figurer, return; end
fil = fullfile(mappe, [navn '.pdf']);
if exist('exportgraphics', 'file') || exist('exportgraphics', 'builtin')
    exportgraphics(fig, fil, 'ContentType', 'vector');
else
    print(fig, fil, '-dpdf', '-bestfit');
end
end

function xline_(x)
% Lodret hjælpelinje (virker også uden xline, før R2018b)
yl = ylim;
plot([x x], [-1e3 1e3], ':', 'Color', [0.4 0.4 0.4], 'LineWidth', 0.8, ...
    'HandleVisibility', 'off');
ylim(yl);
end

function yline_(y)
% Vandret hjælpelinje
xl = xlim;
plot([-1e4 1e4], [y y], ':', 'Color', [0.4 0.4 0.4], 'LineWidth', 0.8, ...
    'HandleVisibility', 'off');
xlim(xl);
end

function s = hhmm(timer)
s = sprintf('%02d:%02d', floor(timer), round(mod(timer, 1)*60));
end

function caxis_sym(D)
m = max(abs(D(~isnan(D))));
if m > 0, caxis([-m m]); end
end

function cm = blaa_roed(n)
% Divergerende farveskala: blå (negativ) - hvid (0) - rød (positiv)
x  = linspace(-1, 1, n)';
b  = [0.13 0.40 0.67];  r = [0.70 0.09 0.17];  w = [1 1 1];
cm = (x < 0).*((1 + x).*w - x.*b) + (x >= 0).*((1 - x).*w + x.*r);
end

function cm = parula_(n)
% parula findes ikke i alle versioner/Octave; brug den hvis den er der
try
    cm = parula(n + 1);  cm = cm(1:n, :);
catch
    cm = jet(n);
end
end
