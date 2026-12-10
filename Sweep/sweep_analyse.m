%% SWEEP_ANALYSE  Udvidet efterbehandling af sweep_raekkeafstand (ingen nye simuleringer).
% Bruger de gemte filer i Resultater/ (Pmax-serien og årlig indstråling pr.
% celle) og genskaber indstrålingen pr. celle og skyggen for hvert tidsskridt
% med celle_indstraaling.m, som bruger samme formler som solpos.slx. At
% genberegningen passer, tjekkes mod den gemte årlige indstråling.
% Orientering og hældning tages fra init_params, ligesom i sweepet.
% Figurerne gemmes som PDF i Figurer/sweep/ (se indstillingerne).
%
% Figurer (filnavn i parentes):
%   1  Skyggehøjde ved vintersolhverv og årligt tab mod d: begrundelse for
%      at skære ved d_maks (skyggehoejde_afskaering)
%   2  Skyggekort h_s/L over døgnet og året for én d (skyggekort)
%   3  Ugentligt tab og energi pr. jordareal, d x uge, én blok pr. kørsel (uge_kort)
%   4  Som 3, interpoleret med konturlinjer (uge_kort_interp)
%   5  Tabt effekt over døgnet og året for én d (tabt_effekt)
%   6  Tab mod d: cellemodel, lineær model og mismatch (tab_modeller)
%   7  Energi pr. jordareal: cellemodel og lineær model (energi_jord_modeller)
%   8  Mismatchens andel af tabet (mismatch_andel)
%   9  Månedligt tab for udvalgte d (maanedligt_tab)
%  10  Tab mod solhøjde (tab_solhoejde)
%  11  Pmax en vinterdag (vinterdag)
%  12  Årlig indstråling pr. cellelag mod d (indstraaling_lag)
%  13  Skyggetimer pr. år mod d (skyggetimer)
 
%% Indstillinger
d_maks = 5;                   % [m] x-aksen skæres her i alle figurer undtagen figur 1
d_vis  = [1.0 1.8 2.5 3.5];   % rækkeafstande til figur 9-11 (nærmeste kørte bruges; optimum tilføjes)
d_kort = 1.8;                 % rækkeafstand til figur 2 og 5
G_min  = 50;                  % [W/m^2] direkte normalstråling, før skygge "tæller"
dag_vinter = 355;             % 21. december
gem_figurer = true;           % gem som PDF til rapporten
bredde = 15;                  % [cm] figurbredde (\textwidth)
 
%% Indlæs
rod = fileparts(fileparts(mfilename('fullpath')));
cd(rod);  addpath(rod, fullfile(rod, 'Sweep'));
init_params                                         % geometri, dt og vejrdata
 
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
d  = [R.d].';
nd = numel(d);
ik = find(abs(d - d_kort) == min(abs(d - d_kort)), 1);      % kørslen til figur 2 og 5
 
%% Tid, vejr og solposition for hvert tidsskridt
t  = double(ref.t(:));                              % [s] UTC fra 1. januar
N  = numel(t);
n_dag = round(86400/dt);                            % tidsskridt pr. døgn
if N ~= 365*n_dag, error('Forventer 365 døgn á %d skridt, fandt %d skridt.', n_dag, N); end
tc   = min(max(t, t_k(1)), t_k(end));              % som Clip i lookup-blokkene
Gh_t  = interp1(t_k, Gh,  tc);
Gbn_t = interp1(t_k, Gbn, tc);
Gdh_t = interp1(t_k, Gdh, tc);
[a_s, g_s] = solar_position1(t);  a_s = a_s(:);  g_s = g_s(:);
 
tl   = t + 3600;                                    % normaltid (UTC+1)
dag  = min(floor(tl/86400) + 1, 365);
uge  = min(ceil(dag/7), 52);
mdr  = month(datetime(2025, 1, 1) + seconds(tl));
time_akse = (0:n_dag - 1)*dt/3600 + 1;              % døgnets tid [h, UTC+1] til kortene
sol  = Gbn_t > G_min;                               % skridt med mærkbar direkte stråling
 
%% Gennemgå kørslerne: referencen først
opt = {'orientering', orientering, 'beta_p', beta_p, 'gamma_p', gamma_p, 'rho', rho, ...
       'b0', b0, 'c_celle', c_celle, 'p_celle', p_celle, 'm', m};
alle = [ref, R];
Pm   = zeros(N, nd + 1);       % Pmax fra cellemodellen [W]
Gm   = zeros(N, nd + 1);       % modulets middelindstråling [W/m^2]
Gok  = zeros(N, nd + 1);       % middelindstråling fra delstrenge uden skygge, /3 pr. delstreng
hs_max = zeros(nd + 1, 1);  hs_middag = zeros(nd + 1, 1);
t_skygge = zeros(nd + 1, 1);  t_skygge_geo = zeros(nd + 1, 1);
afvig_H = zeros(nd + 1, 1);
H_lag   = zeros(nd + 1, 6);    % årlig indstråling pr. lag (1 = nederst) [kWh/m^2]
i_middag = find(dag == dag_vinter);  [~, j] = max(a_s(i_middag));  i_middag = i_middag(j);
for k = 1:nd + 1
    r = alle(k);
    [P_k, geo_k] = skygge_parametre('d', r.d, opt{:});
    [G, f, h_s] = celle_indstraaling(P_k, a_s, g_s, Gh_t, Gbn_t, Gdh_t);
 
    % Kontrol: genberegnet årlig indstråling mod den gemte fra simuleringen
    H = sum(G, 2)*dt/3.6e6;
    afvig_H(k) = 100*max(abs(H - r.H_celle)./r.H_celle);
 
    Pm(:, k) = double(r.Pmax(:));
    Gm(:, k) = mean(G, 1).';
    for s = 1:3                                     % delstrenge: celle 1-20, 21-40, 41-60
        c = (s - 1)*20 + (1:20);
        uskygget = ~any(f(c, :) > 0, 1);
        Gok(:, k) = Gok(:, k) + (uskygget.*mean(G(c, :), 1)).'/3;
    end
 
    hsL = h_s(:)/geo_k.L;
    hs_max(k)    = max([0; hsL(sol)]);
    hs_middag(k) = hsL(i_middag);
    skygge = any(f > 0, 1).';
    t_skygge(k)     = nnz(skygge & sol)*dt/3600;
    t_skygge_geo(k) = nnz(skygge & a_s > 0)*dt/3600;
    for l = 1:max(geo_k.lag)
        H_lag(k, l) = mean(r.H_celle(geo_k.lag == l));
    end
    if k == ik + 1
        % Ren geometri: skyggen vises, når solen står foran modulet, uanset
        % vejret. Så bliver kortet glat og viser kun, hvor høj skyggen er.
        cos_th = sind(a_s)*cosd(beta_p) + cosd(a_s)*sind(beta_p).*cosd(g_s - gamma_p);
        kort_hs = reshape(hsL, n_dag, 365);           % til figur 2
        kort_hs(reshape(~(a_s > 0 & cos_th > 0), n_dag, 365)) = NaN;
        geo_kort = geo_k;
    end
end
if max(afvig_H) > 0.5
    warning('Genberegnet indstråling afviger op til %.2f %% fra simuleringen. Tjek at init_params passer til sweepet.', max(afvig_H));
else
    fprintf('Genberegnet indstråling passer med simuleringen (maks. afvigelse %.3f %%).\n', max(afvig_H));
end
 
%% Simple modeller ud fra referencens effekt
% (a) lineær: effekten følger modulets middelindstråling
% (b) delstreng: en delstreng med blot én (delvist) skygget celle er tabt helt
Pref = Pm(:, 1);
fak  = zeros(size(Gm));  ok = Gm(:, 1) > 0;
fak(ok, :) = Gm(ok, :)./Gm(ok, 1);
P_lin = Pref.*fak;
fak(:) = 0;
fak(ok, :) = Gok(ok, :)./Gm(ok, 1);
P_del = Pref.*fak;
 
E      = sum(Pm(:, 2:end), 1).'*dt/3.6e6;         % [kWh/år]
W      = [R.W].';
tab    = 100*(1 - E/ref.E_kWh);
tab_H  = 100*(1 - mean(Gm(:, 2:end), 1).'/mean(Gm(:, 1)));
tab_lin = 100*(1 - sum(P_lin(:, 2:end), 1).'/sum(Pref));
tab_del = 100*(1 - sum(P_del(:, 2:end), 1).'/sum(Pref));
E_jord     = E./(d.*W);
E_jord_lin = (1 - tab_lin/100)*ref.E_kWh./(d.*W);
E_jord_del = (1 - tab_del/100)*ref.E_kWh./(d.*W);
 
T = table(d, [R.GCR].', hs_middag(2:end), hs_max(2:end), t_skygge(2:end), ...
    tab, tab_H, tab - tab_H, tab_lin, tab_del, E_jord, [R.n_fejl].', ...
    'VariableNames', {'d_m', 'GCR', 'hsL_middag_21dec', 'hsL_max', 'Skyggetimer', ...
    'Tab_pct', 'Tab_indstr_pct', 'Mismatch_pct', 'Tab_lineaer_pct', 'Tab_delstreng_pct', ...
    'E_jord_kWh_m2', 'Fejl'});
disp(T)
writetable(T, fullfile(rod, 'Resultater', sprintf('analyse_%s_beta%g.csv', orientering, beta_p)));
 
 
%% Fælles opsætning af figurerne
v    = d <= d_maks + 1e-9;                          % kørsler inden for x-aksen
[~, iv] = min(abs(d - d_vis(:).'), [], 1);
[~, i_opt] = max(E_jord);                           % optimum pr. jordareal
iv = unique([iv(:); i_opt]).';
navn = [{'Uskygget'}, arrayfun(@(x) kt(sprintf('d = %.1f m', x)), d(iv).', 'UniformOutput', false)];
navn{find(iv == i_opt) + 1} = [navn{find(iv == i_opt) + 1} ' (optimum)'];
blaa = [0 0.447 0.741];  orange = [0.850 0.325 0.098];  lilla = [0.494 0.184 0.556];
graa = [0.45 0.45 0.45];
f_d  = sekventiel(numel(iv));                       % mørk = lille d, lys = stor d
lw   = 1.2;  ms = 4;
mdr_navn  = {'jan', 'feb', 'mar', 'apr', 'maj', 'jun', 'jul', 'aug', 'sep', 'okt', 'nov', 'dec'};
mdr_start = [1 32 60 91 121 152 182 213 244 274 305 335];
mappe = fullfile(rod, 'Figurer', 'sweep');
if gem_figurer && ~exist(mappe, 'dir'), mkdir(mappe); end
 
%% Figur 1: skyggehøjde ved vintersolhverv og årligt tab (afskæring ved d_maks)
% Ved middag 21. december falder h_s/L lineært med d: h_s/L = 1 - d/d_0,
% hvor d_0 = L*sin(alpha_s + beta)/sin(alpha_s) er afstanden, hvor skyggen
% netop forsvinder. Hældningen er -1/d_0.
hm  = hs_middag(2:end);
ok1 = hm > 1e-3;
p   = polyfit(d(ok1), hm(ok1), 1);
d_0 = -p(2)/p(1);
fprintf('Middag 21. dec.: h_s/L = %.3f %+.4f*d, d_0 = %.2f m, hældning %.3f pr. m (h_s: %.3f m pr. m).\n', ...
    p(2), p(1), d_0, p(1), p(1)*geo_kort.L);
 
fig = figure('Name', 'Skyggehøjde og afskæring', 'Color', 'w');
tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile;
patch([d_maks 8 8 d_maks], [0 0 1.08 1.08], [0.92 0.92 0.92], 'EdgeColor', 'none', ...
    'HandleVisibility', 'off'); hold on
h1 = plot(d, hm, '-o', 'Color', blaa, 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms);
h2 = plot(d, hs_max(2:end), '-s', 'Color', orange, 'MarkerFaceColor', orange, 'LineWidth', 2, 'MarkerSize', ms);
xline(d_0, ':', kt(sprintf('d_0 = %.1f m', d_0)), 'Color', blaa, 'LineWidth', lw, ...
    'LabelVerticalAlignment', 'middle', 'LabelOrientation', 'horizontal', 'HandleVisibility', 'off');
text(d_maks + 0.1, 0.75, 'Udeladt i de øvrige figurer', 'FontSize', 9, 'Color', graa);
ylim([0 1.08]);  ylabel('Skyggehøjde h_s/L');
legend([h1 h2], 'Ved middag 21. december', ...
    sprintf('Største i året (direkte stråling > %g W/m^2)', G_min), 'Location', 'southeast');
ax(2) = nexttile;
lo = 0.02;  hi = 100;
patch([d_maks 8 8 d_maks], [lo lo hi hi], [0.92 0.92 0.92], 'EdgeColor', 'none', ...
    'HandleVisibility', 'off'); hold on
semilogy(d, tab, '-o', 'Color', blaa, 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms);
semilogy(d, tab_H, '--s', 'Color', orange, 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms);
semilogy(d, tab - tab_H, '-.^', 'Color', lilla, 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms);
yline(1, '--', '1 %', 'Color', graa, 'LabelHorizontalAlignment', 'left', 'HandleVisibility', 'off');
set(gca, 'YScale', 'log');  ylim([lo hi]);
yticks([0.1 1 10 100]);  yticklabels({'0.1', '1', '10', '100'});
ylabel('Årligt tab [%]');  xlabel('Rækkeafstand d [m]');
legend('Elektrisk (cellemodel)', 'Indstråling alene', 'Mismatch', 'Location', 'northeast');
set(ax, 'XLim', [1 max(d)]);  grid(ax, 'on');  set(ax, 'Layer', 'top', 'Box', 'on');
linkaxes(ax, 'x');  komma(ax);
gem(fig, mappe, 'skyggehoejde_afskaering', bredde, 13, gem_figurer, 'vector');
 
%% Figur 2: skyggekort for én d (ren geometri)
fig = figure('Name', sprintf('Skyggekort, d = %.1f m', d(ik)), 'Color', 'w');
imagesc(1:365, time_akse, kort_hs, 'AlphaData', ~isnan(kort_hs)); axis xy; hold on
contour(1:365, time_akse, kort_hs, [0.25 0.5 0.75], 'k', 'LineWidth', 0.6, 'ShowText', 'on', ...
    'LabelSpacing', 400, 'LabelFormat', @kommatal);
colormap(gca, parula);  clim([0 1]);
cb = colorbar;  cb.Label.String = 'Skyggehøjde h_s/L';
title(kt(sprintf('Rækkeafstand d = %.1f m', d(ik))), 'FontWeight', 'normal');
xticks(mdr_start);  xticklabels(mdr_navn);  ylim([3 22]);  yticks(4:2:22);
ylabel('Normaltid (UTC+1) [h]');  grid off;  set(gca, 'Layer', 'top', 'Box', 'on');
komma([gca cb]);
gem(fig, mappe, 'skyggekort', bredde, 8, gem_figurer, 'image');
 
%% Figur 3 og 4: ugentligt tab og energi pr. jordareal, d x uge
E_uge = zeros(nd + 1, 52);
for k = 1:nd + 1
    E_uge(k, :) = accumarray(uge, Pm(:, k), [52 1]).'*dt/3.6e6;
end
tab_uge  = 100*(1 - E_uge(2:end, :)./E_uge(1, :));
jord_uge = E_uge(2:end, :)./(d.*W);
dv = d(v);
felter = {tab_uge(v, :), jord_uge(v, :)};
cb_navn = {'Skyggetab [%]', {'Energi pr. jordareal', '[kWh/(m^2 · uge)]'}};
 
% Figur 3: én blok pr. kørsel, men med den rigtige d-akse (tætte kørsler
% omkring toppen giver smalle blokke, ikke større afstand på aksen)
kant_d = [dv(1) - (dv(2) - dv(1))/2; (dv(1:end-1) + dv(2:end))/2; dv(end) + (dv(end) - dv(end-1))/2];
kant_u = 0.5:1:52.5;
fig = figure('Name', 'Tab og energi over året', 'Color', 'w');
tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
clear ax
for j = 1:2
    ax(j) = nexttile;
    C = felter{j};  C = [C, C(:, end); C(end, :), C(end, end)];   % pcolor bruger kanter
    pcolor(kant_u, kant_d, C);  shading flat;  axis xy
    cb = colorbar;  cb.Label.String = cb_navn{j};
    ylabel('Rækkeafstand d [m]');  yticks(1:0.5:d_maks);
end
xlabel('Uge');  set(ax, 'Layer', 'top', 'Box', 'on', 'TickDir', 'out');
komma(ax);
gem(fig, mappe, 'uge_kort', bredde, 12, gem_figurer, 'image');
 
% Figur 4: interpoleret (glat) med konturlinjer
dq = linspace(1, d_maks, 300).';  uq = linspace(1, 52, 400);
niv = {[10 20 40 60], []};      % energien svinger med vejret: ingen konturer dér
fig = figure('Name', 'Tab og energi over året, interpoleret', 'Color', 'w');
tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
clear ax
for j = 1:2
    ax(j) = nexttile;
    Z = interp2(1:52, dv, felter{j}, uq, dq, 'linear');
    imagesc(uq, dq, Z); axis xy; hold on
    if ~isempty(niv{j})
        contour(uq, dq, Z, niv{j}, 'k', 'LineWidth', 0.5, 'ShowText', 'on', ...
            'LabelSpacing', 300, 'LabelFormat', @kommatal);
    end
    cb = colorbar;  cb.Label.String = cb_navn{j};
    ylabel('Rækkeafstand d [m]');  yticks(1:0.5:d_maks);
end
xlabel('Uge');  set(ax, 'Layer', 'top', 'Box', 'on', 'TickDir', 'out');
komma(ax);
gem(fig, mappe, 'uge_kort_interp', bredde, 12, gem_figurer, 'image');
 
%% Figur 5: tabt effekt over døgnet og året for én d
dP = reshape(Pref - Pm(:, ik + 1), n_dag, 365);
dP(reshape(a_s <= 0, n_dag, 365)) = NaN;            % nat: hvid
fig = figure('Name', sprintf('Tabt effekt, d = %.1f m', d(ik)), 'Color', 'w');
imagesc(1:365, time_akse, dP, 'AlphaData', ~isnan(dP)); axis xy
cb = colorbar;  cb.Label.String = 'Tabt effekt [W]';
title(kt(sprintf('Rækkeafstand d = %.1f m', d(ik))), 'FontWeight', 'normal');
xticks(mdr_start);  xticklabels(mdr_navn);  ylim([3 22]);  yticks(4:2:22);
ylabel('Normaltid (UTC+1) [h]');  grid off;  set(gca, 'Layer', 'top', 'Box', 'on');
komma([gca cb]);
gem(fig, mappe, 'tabt_effekt', bredde, 8, gem_figurer, 'image');
 
%% Figur 6: tab mod d, cellemodel og lineær model
fig = figure('Name', 'Tab: cellemodel og lineær model', 'Color', 'w');
plot(d(v), tab(v), '-o', 'Color', blaa, 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms); hold on
plot(d(v), tab_lin(v), '--s', 'Color', orange, 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms);
plot(d(v), tab(v) - tab_lin(v), '-.^', 'Color', lilla, 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms);
xlim([1 d_maks]);  grid on;  box on
xlabel('Rækkeafstand d [m]');  ylabel('Årligt tab [%]');
legend('Cellemodel', 'Lineær model (indstråling)', 'Forskel (mismatch)', 'Location', 'northeast');
komma(gca);
gem(fig, mappe, 'tab_modeller', bredde, 7, gem_figurer, 'vector');
 
%% Figur 7: energi pr. jordareal, cellemodel og lineær model
[Em, im]   = max(E_jord(v));
[El, il]   = max(E_jord_lin(v));
dvv = d(v);
fig = figure('Name', 'Energi pr. jordareal: cellemodel og lineær model', 'Color', 'w');
h1 = plot(d(v), E_jord(v), '-o', 'Color', blaa, 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms);
hold on
h2 = plot(d(v), E_jord_lin(v), '--s', 'Color', orange, 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms);
h3 = plot(dvv(im), Em, 'o', 'Color', blaa, 'MarkerFaceColor', blaa, 'MarkerSize', ms + 2);
h4 = plot(dvv(il), El, 's', 'Color', orange, 'MarkerFaceColor', orange, 'MarkerSize', ms + 2);
xlim([1 d_maks]);  ylim([0 1.2*max(E_jord_lin(v))]);  grid on;  box on
xlabel('Rækkeafstand d [m]');  ylabel('Energi pr. jordareal [kWh/(m^2 · år)]');
legend([h1 h2 h3 h4], 'Cellemodel', 'Lineær model (indstråling)', ...
    kt(sprintf('Maks., cellemodel: %.1f ved d = %.2f m', Em, dvv(im))), ...
    kt(sprintf('Maks., lineær: %.1f ved d = %.2f m', El, dvv(il))), 'Location', 'northeast');
komma(gca);
gem(fig, mappe, 'energi_jord_modeller', bredde, 7, gem_figurer, 'vector');
 
%% Figur 8: mismatchens andel af tabet
fig = figure('Name', 'Mismatchandel', 'Color', 'w');
plot(d(v), 100*(tab(v) - tab_H(v))./tab(v), '-o', 'Color', lilla, 'MarkerFaceColor', 'w', ...
    'LineWidth', lw, 'MarkerSize', ms);
xlim([1 d_maks]);  ylim([0 50]);  grid on;  box on
xlabel('Rækkeafstand d [m]');  ylabel({'Mismatch som andel', 'af det elektriske tab [%]'});
komma(gca);
gem(fig, mappe, 'mismatch_andel', bredde, 6, gem_figurer, 'vector');
 
%% Figur 9: månedligt tab
E_mdr = zeros(12, nd + 1);
for k = 1:nd + 1
    E_mdr(:, k) = accumarray(mdr, Pm(:, k), [12 1])*dt/3.6e6;
end
fig = figure('Name', 'Månedligt tab', 'Color', 'w');
b = bar(1:12, 100*(1 - E_mdr(:, iv + 1)./E_mdr(:, 1)), 'EdgeColor', 'none');
for j = 1:numel(b), b(j).FaceColor = f_d(j, :); end
xticks(1:12);  xticklabels(mdr_navn);  grid on;  box on
ylabel('Tab [%]');  legend(navn(2:end), 'Location', 'northoutside', 'NumColumns', 3);
ylim([0 100]);
komma(gca);
gem(fig, mappe, 'maanedligt_tab', bredde, 7, gem_figurer, 'vector');
 
%% Figur 10: tab mod solhøjde
kant = 0:5:60;  bin = discretize(a_s, kant);  ib = ~isnan(bin);
fig = figure('Name', 'Tab mod solhøjde', 'Color', 'w');
hold on
for j = 1:numel(iv)
    S  = accumarray(bin(ib), Pm(ib, iv(j) + 1), [numel(kant) - 1 1]);
    S0 = accumarray(bin(ib), Pref(ib),          [numel(kant) - 1 1]);
    plot(kant(1:end - 1) + 2.5, 100*(1 - S./S0), '-o', 'Color', f_d(j, :), ...
        'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms);
end
grid on;  box on;  xlim([0 60]);  ylim([0 80]);
xlabel('Solhøjde [°]');  ylabel('Tab [%]');  legend(navn(2:end));
komma(gca);
gem(fig, mappe, 'tab_solhoejde', bredde, 7, gem_figurer, 'vector');
 
%% Figur 11: dagsprofil en vinterdag
i8 = find(dag == dag_vinter);
fig = figure('Name', 'Pmax en vinterdag', 'Color', 'w');
plot(mod(tl(i8), 86400)/3600, Pm(i8, 1), '--', 'Color', 'k', 'LineWidth', 1.5); hold on
for j = 1:numel(iv)
    plot(mod(tl(i8), 86400)/3600, Pm(i8, iv(j) + 1), '-', 'Color', f_d(j, :), 'LineWidth', lw);
end
xlim([8 16]);  grid on;  box on
xlabel('Normaltid (UTC+1) [h]');  ylabel('Effekt [W]');  legend(navn, 'Location', 'northeast');
komma(gca);
gem(fig, mappe, 'vinterdag', bredde, 7, gem_figurer, 'vector');
 
%% Figur 12: årlig indstråling pr. cellelag mod d
% Alle 10 celler i et lag får samme indstråling (uendelige rækker), så
% modulbilledet består kun af seks værdier. Her vises de seks lag mod d.
H_pct = 100*H_lag(2:end, :)./H_lag(1, :);
n_lag = size(H_lag, 2);
f_l   = sekventiel(n_lag);
fig = figure('Name', 'Indstråling pr. cellelag', 'Color', 'w');
hold on
for l = n_lag:-1:1
    plot(d(v), H_pct(v, l), '-', 'Color', f_l(l, :), 'LineWidth', lw);
end
lagnavn = arrayfun(@(l) sprintf('Lag %d', l), n_lag:-1:1, 'UniformOutput', false);
lagnavn{1} = sprintf('Lag %d (øverst)', n_lag);  lagnavn{end} = 'Lag 1 (nederst)';
xlim([1 d_maks]);  grid on;  box on
xlabel('Rækkeafstand d [m]');  ylabel({'Lagets indstråling i forhold', 'til uskygget modul [%]'});
legend(lagnavn, 'Location', 'southeast');
komma(gca);
gem(fig, mappe, 'indstraaling_lag', bredde, 7, gem_figurer, 'vector');
 
%% Figur 13: skyggetimer pr. år
fig = figure('Name', 'Skyggetimer', 'Color', 'w');
plot(d(v), t_skygge_geo(find(v) + 1), '--s', 'Color', orange, 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms); hold on
plot(d(v), t_skygge(find(v) + 1), '-o', 'Color', blaa, 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms);
xlim([1 d_maks]);  grid on;  box on
xlabel('Rækkeafstand d [m]');  ylabel('Timer med skygge pr. år');
legend('Solen over horisonten', sprintf('Direkte stråling over %g W/m^2', G_min));
komma(gca);
gem(fig, mappe, 'skyggetimer', bredde, 7, gem_figurer, 'vector');
 
%% Hjælpefunktioner
function s = kt(s)
%KT  Decimalkomma i tekst.
s = regexprep(s, '(\d)\.(\d)', '$1,$2');
end
 
function s = kommatal(v)
%KOMMATAL  Konturetiketter med decimalkomma.
s = strrep(compose('%g', v), '.', ',');
end
 
function komma(ax)
%KOMMA  Decimalkomma på aksernes og farvebjælkernes tal. Kaldes til sidst.
for a = ax(:).'
    if isa(a, 'matlab.graphics.illustration.ColorBar')
        a.Ticks = a.Ticks;                          % lås tallene, før teksten låses
        a.TickLabels = strrep(a.TickLabels, '.', ',');
        continue
    end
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
 
function c = sekventiel(n)
%SEKVENTIEL  n farver fra mørkeblå til lys turkis (mørk = lille d).
k = [0.05 0.11 0.35; 0.13 0.40 0.72; 0.20 0.62 0.78; 0.36 0.74 0.56];
c = interp1(linspace(0, 1, size(k, 1)), k, linspace(0, 1, max(n, 2)));
c = c(1:n, :);
end
 
function gem(fig, mappe, navn, bredde, hoejde, gem_den, type)
%GEM  Fast størrelse og PDF til rapporten. type: 'vector' (linjer) eller 'image' (kort).
if ~gem_den, return, end
fig.Units = 'centimeters';  fig.Position(3:4) = [bredde hoejde];
fil = fullfile(mappe, [navn '.pdf']);
if strcmp(type, 'image')
    exportgraphics(fig, fil, 'ContentType', 'image', 'Resolution', 300);
else
    exportgraphics(fig, fil, 'ContentType', 'vector');
end
end
 