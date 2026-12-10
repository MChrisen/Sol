%% LCOE_PLOTS  Figurer til den økonomisk optimale rækkeafstand.
% Bruger lcoe_model.m (parametrene står dér), sweep-resultaterne i
% Resultater/ og analyse_*.csv fra sweep_analyse.m (den lineære model).
% Figurerne gemmes som PDF i Figurer/lcoe/ i samme stil som sweep_analyse.m.
%
% Figurer (filnavn i parentes):
%   1  LCOE mod d for cellemodellen (lcoe_d)
%   2  LCOE delt op i modul- og jorddel (lcoe_opdeling)
%   3  LCOE/LCOE_min mod d for flere kappa (lcoe_flad_bund)
%   4  Grafisk optimum: E'/E og b/(a + b*d) (lcoe_grafisk_optimum)
%   5  Optimalt d og GCR mod kappa, jordpris på øverste akse (lcoe_kappa)
%   6  Optimalt d over jordpris x systempris, farvebånd (lcoe_kontur)
%   7  Samme som 6 med glidende farver (lcoe_kontur_interp)
%   8  Tab, energi pr. jordareal og LCOE mod d med begge optima (lcoe_oversigt)
%   9  Energi pr. jordareal mod LCOE (lcoe_pareto)
%  10  Tornado: følsomhed af d_opt og LCOE_min (lcoe_tornado)

%% Indstillinger (LCOE-parametrene står i lcoe_model.m)
prm = lcoe_model();                     % parametrene fra lcoe_model.m
orientering = 'landskab';  beta_p = 35;
d_maks      = 8;                        % [m] x-aksen i figurerne mod d (sweepet går til 8 m)
kappa_liste = [0.002 0.005 0.01 0.02 0.05];   % [1/m^2] til figur 3
tol         = 0.01;                     % figur 3: "næsten lige så godt" = højst 1 % over minimum
jord_akse   = linspace(0, 60, 121);     % [kr/m^2] figur 6
pris_akse   = linspace(1, 8, 71);       % [kr/Wp]  figur 6
niv_kontur  = [1.5:0.25:4, 4.5:0.5:6, 7 8];  % [m] konturlinjer i figur 6
niv_tekst   = [2 2.5 3 3.5 4 5 6 8];   % [m] konturlinjer med tal (figur 6 og 7)
tornado_pct = 20;                       % [%]      figur 10: +/- ændring af hver parameter
d_pareto    = [1 1.2 1.5 2 3 4 5 8];    % [m] punkter med tekst i figur 9
gem_figurer = true;                     % gem som PDF til rapporten
bredde      = 15;                       % [cm] figurbredde (\textwidth)

%% Energi pr. modul fra sweepet
rod   = fileparts(fileparts(mfilename('fullpath')));
mappe = fullfile(rod, 'Resultater');
filer = dir(fullfile(mappe, sprintf('sweep_%s_beta%g_d*.mat', orientering, beta_p)));
if isempty(filer), error('Ingen sweep-resultater for %s, beta = %g.', orientering, beta_p); end
d = zeros(numel(filer), 1);  E = d;
for i = 1:numel(filer)
    s = load(fullfile(filer(i).folder, filer(i).name), 'd', 'E_kWh', 'W', 'L');
    d(i) = s.d;  E(i) = s.E_kWh;  W = s.W;  L = s.L;
end
[d, i] = sort(d);  E = E(i);
E_ref = load(fullfile(mappe, sprintf('sweep_%s_beta%g_ref.mat', orientering, beta_p)), 'E_kWh').E_kWh;

% Lineær model (effekten følger modulets middelindstråling) fra sweep_analyse.m.
% Bruges kun til sammenligningen, der skrives i kommandovinduet.
csv = fullfile(mappe, sprintf('analyse_%s_beta%g.csv', orientering, beta_p));
if ~exist(csv, 'file'), error('Mangler %s. Kør sweep_analyse.m først.', csv); end
T = readtable(csv);
E_lin = interp1(T.d_m, (1 - T.Tab_lineaer_pct/100)*E_ref, d);   % [kWh/år]
tab   = 100*(1 - E/E_ref);                                      % [%]

df  = linspace(d(1), d(end), 701).';           % fint gitter mellem de kørte d
Ef  = interp1(d, E, df, 'pchip');              % [kWh/år]
Elf = interp1(d, E_lin, df, 'pchip');

%% Eget tilfælde
[L0, a, b, kappa0] = lcoe_model(df, Ef, W, prm);
[L_min, j, rand0] = find_opt(L0);
L_lin = lcoe_model(df, Elf, W, prm);
[Lmin_lin, j_lin] = find_opt(L_lin);
[~, j_E] = max(Ef./(df*W));                    % optimum for energi pr. jordareal
fprintf('a = %.1f kr/år, b = %.2f kr/(m år), kappa = %.4g 1/m^2\n', a, b, kappa0);
fprintf('Cellemodel:     LCOE_min = %.3f kr/kWh ved d = %.2f m (GCR = %.2f), tab %.1f %%\n', ...
    L_min, df(j), L/df(j), 100*(1 - Ef(j)/E_ref));
fprintf('Lineær model:   LCOE_min = %.3f kr/kWh ved d = %.2f m (GCR = %.2f)\n', Lmin_lin, df(j_lin), L/df(j_lin));
fprintf('Cellemodellens LCOE ved den lineære models optimum: %.3f kr/kWh (+%.2f %%)\n', ...
    L0(j_lin), 100*(L0(j_lin)/L_min - 1));
fprintf('Maks. energi pr. jordareal ved d = %.2f m, hvor LCOE = %.3f kr/kWh (+%.1f %%)\n', ...
    df(j_E), L0(j_E), 100*(L0(j_E)/L_min - 1));
if rand0
    warning('Optimum ligger ved kanten af de kørte d. Det sande optimum kan ligge udenfor: udvid sweepet.');
end
disp(table(d, L./d, E, interp1(df, L0, d), 'VariableNames', {'d_m', 'GCR', 'E_kWh', 'LCOE_kr_kWh'}));

%% Fælles opsætning
blaa = [0 0.447 0.741];  orange = [0.850 0.325 0.098];  lilla = [0.494 0.184 0.556];
graa = [0.45 0.45 0.45];  groen = [0.466 0.674 0.188];
lw = 1.2;  ms = 4;
v  = d <= d_maks + 1e-9;                       % kørsler inden for x-aksen
fmappe = fullfile(rod, 'Figurer', 'lcoe');
if gem_figurer && ~exist(fmappe, 'dir'), mkdir(fmappe); end

%% Figur 1: LCOE mod d
fig = figure('Name', 'LCOE mod rækkeafstand', 'Color', 'w');
tiledlayout(1, 1, 'Padding', 'compact');
ax = nexttile;
h1 = plot(df, L0, '-', 'Color', blaa, 'LineWidth', lw); hold on
h2 = plot(d(v), interp1(df, L0, d(v)), 'o', 'Color', blaa, 'MarkerFaceColor', 'w', 'MarkerSize', ms);
h3 = plot(df(j), L_min, 'o', 'Color', orange, 'MarkerFaceColor', orange, 'MarkerSize', 6);
ylim([floor(20*L_min)/20, 0.7]);  xlim([d(1) d_maks]);
grid on;  box on
xlabel('Rækkeafstand d [m]');  ylabel('LCOE [kr/kWh]');
legend([h1 h2 h3], 'Cellemodel', 'Simulerede d', ...
    kt(sprintf('Laveste LCOE: %.3f kr/kWh ved d = %.2f m', L_min, df(j))), 'Location', 'northeast');
gx = gcr_akse(ax, L);
komma([ax gx]);
gem(fig, fmappe, 'lcoe_d', bredde, 8, gem_figurer);

%% Figur 2: LCOE delt op i modul- og jorddel
fig = figure('Name', 'LCOE: modul og jord', 'Color', 'w');
tiledlayout(1, 1, 'Padding', 'compact');
ax = nexttile;
ha = area(df, [a./Ef, b*df./Ef], 'LineStyle', 'none'); hold on
ha(1).FaceColor = blaa;  ha(2).FaceColor = orange;
ho = xline(df(j), '--', 'Color', 'k', 'LineWidth', 1.8);
ylim([0 0.7]);  xlim([d(1) d_maks]);
grid on;  set(ax, 'Layer', 'top');
xlabel('Rækkeafstand d [m]');  ylabel('LCOE [kr/kWh]');
legend([fliplr(ha) ho], 'Jord', 'Modul, stativ, installation og D&V', ...
    kt(sprintf('Laveste LCOE, d = %.2f m', df(j))), 'Location', 'northeast');
gx = gcr_akse(ax, L);
komma([ax gx]);
gem(fig, fmappe, 'lcoe_opdeling', bredde, 8, gem_figurer);

%% Figur 3: LCOE/LCOE_min mod d for flere kappa
fig = figure('Name', 'Hvor flad er bunden?', 'Color', 'w');
tiledlayout(1, 1, 'Padding', 'compact');
ax = nexttile;  hold on
kaps = sort([kappa_liste, kappa0]);
farver = sekventiel(numel(kaps));
navne = {};  hh = gobjects(0);
for q = 1:numel(kaps)
    kap = kaps(q);
    Lk = (1 + kap*W*df)./Ef;                    % skalering er ligegyldig, når der normeres
    [Lm, m, er_rand] = find_opt(Lk);
    if kap == kappa0
        hh(end+1) = plot(df, Lk/Lm, 'k', 'LineWidth', 2);                         %#ok<SAGROW>
        navne{end+1} = kt(sprintf('Egne parametre, \\kappa = %.4f m^{-2}', kap)); %#ok<SAGROW>
        plot(df(m), 1, 'ko', 'MarkerFaceColor', 'k', 'HandleVisibility', 'off');
    else
        hh(end+1) = plot(df, Lk/Lm, 'Color', farver(q, :), 'LineWidth', lw);      %#ok<SAGROW>
        navne{end+1} = kt(sprintf('\\kappa = %g m^{-2}', kap));                   %#ok<SAGROW>
        plot(df(m), 1, 'o', 'Color', farver(q, :), 'MarkerFaceColor', farver(q, :), 'HandleVisibility', 'off');
    end
    ok = Lk/Lm <= 1 + tol;
    fprintf('kappa = %.4f: d_opt = %.2f m%s, inden for %g %%: d = %.2f-%.2f m\n', kap, df(m), ...
        repmat(' (kant)', 1, double(er_rand)), 100*tol, min(df(ok)), max(df(ok)));
end
yline(1 + tol, '--', sprintf('+%g %%', 100*tol), 'Color', graa, 'HandleVisibility', 'off');
ylim([0.99, 1.10]);  xlim([d(1) d_maks]);
grid on;  box on
xlabel('Rækkeafstand d [m]');  ylabel('LCOE / LCOE_{min}');
legend(hh, navne, 'Location', 'northeast');
gx = gcr_akse(ax, L);
komma([ax gx]);
gem(fig, fmappe, 'lcoe_flad_bund', bredde, 8, gem_figurer);

%% Figur 4: grafisk optimum, E'/E mod b/(a + b*d)
dE = gradient(Ef, df);                          % [kWh/(år m)]
fig = figure('Name', 'Grafisk optimum', 'Color', 'w');
tiledlayout(1, 1, 'Padding', 'compact');
ax = nexttile;
semilogy(df, 100*dE./Ef, '-', 'Color', blaa, 'LineWidth', lw); hold on
semilogy(df, 100*b./(a + b*df), '-', 'Color', orange, 'LineWidth', lw);
semilogy(df(j), 100*b/(a + b*df(j)), 'ko', 'MarkerFaceColor', 'k');
xlim([d(1) d_maks]);  ylim([0.1 100]);
yticks([0.1 1 10 100]);  yticklabels({'0.1', '1', '10', '100'});
grid on;  xlabel('Rækkeafstand d [m]');  ylabel('Relativ ændring pr. meter [%/m]');
legend('Energi: E''(d)/E(d)', 'Omkostning: b/(a + b d)', kt(sprintf('Laveste LCOE, d = %.2f m', df(j))), ...
    'Location', 'northeast');
gx = gcr_akse(ax, L);
komma([ax gx]);
gem(fig, fmappe, 'lcoe_grafisk_optimum', bredde, 8, gem_figurer);

%% Figur 5: optimalt d og GCR mod kappa, med jordpris på øverste akse
% For stort kappa nærmer optimum sig d for maks. energi pr. jordareal.
kap_fin = logspace(-4, 0, 400);
d_opt = zeros(size(kap_fin));  ved_kant = false(size(kap_fin));
for m = 1:numel(kap_fin)
    [~, q, ved_kant(m)] = find_opt((1 + kap_fin(m)*W*df)./Ef);
    d_opt(m) = df(q);
end
d_opt(ved_kant) = NaN;                          % optimum uden for de kørte d vises ikke
kap_lim = [min(kap_fin(~ved_kant)), kap_fin(end)];
CRF0 = prm.r*(1 + prm.r)^prm.n/((1 + prm.r)^prm.n - 1);
fig = figure('Name', 'Optimal rækkeafstand mod kappa', 'Color', 'w');
t5 = tiledlayout(1, 1, 'Padding', 'compact');
ax = nexttile;
h1 = semilogx(kap_fin, d_opt, '-', 'Color', blaa, 'LineWidth', 1.5); hold on
h2 = yline(df(j_E), ':', 'Color', groen, 'LineWidth', 1.5);
xline(kappa0, '--', 'Color', graa, 'HandleVisibility', 'off');   % hjælpelinjer ud til alle fire akser
yline(df(j), '--', 'Color', graa, 'HandleVisibility', 'off');
h3 = plot(kappa0, df(j), 'o', 'Color', orange, 'MarkerFaceColor', orange, 'MarkerSize', 6);
xlim(kap_lim);  ylim([1 d(end)]);  ylabel('Optimal d [m]');
xlabel('\kappa = CRF c_{jord} / (CRF C_{modul} + C_{DV}) [m^{-2}]');
grid on;  box on
yyaxis right
g_tick = [1 0.8 0.6 0.5 0.4 0.3 0.25 0.2 0.15 0.125];
g_tick = g_tick(L./g_tick >= 1 & L./g_tick <= d(end));
set(gca, 'YLim', [1 d(end)], 'YTick', sort(L./g_tick), ...
    'YTickLabel', compose('%g', sort(g_tick, 'descend')), 'YColor', 'k');
ylabel('Optimal GCR');
yyaxis left;  set(gca, 'YColor', 'k');
legend([h1 h3 h2], 'Optimal rækkeafstand', ...
    kt(sprintf('Egne parametre, d = %.2f m (GCR = %.2f)', df(j), L/df(j))), ...
    kt(sprintf('Maks. energi pr. jordareal, d = %.2f m', df(j_E))), 'Location', 'northeast');
% Øverste akse: den jordpris, der giver kappa, med egne system- og driftspriser
axj = axes(t5);  axj.Layout.Tile = 1;
c_til_kap = @(c) CRF0*c/(CRF0*prm.pris_Wp*prm.P_stc + prm.DV_Wp*prm.P_stc);
c_tick = [1 3 10 30 100 300 1000];
c_tick = c_tick(c_til_kap(c_tick) >= kap_lim(1) & c_til_kap(c_tick) <= kap_lim(2));
set(axj, 'Color', 'none', 'XScale', 'log', 'XAxisLocation', 'top', 'YTick', [], ...
    'XLim', ax.XLim, 'XTick', c_til_kap(c_tick), 'XTickLabel', compose('%g', c_tick), ...
    'XMinorTick', 'off', 'Box', 'off', 'HitTest', 'off', 'PickableParts', 'none');
axj.YAxis.Visible = 'off';
xlabel(axj, 'Jordpris ved egne system- og driftspriser [kr/m^2]');
linkaxes([ax axj], 'x');  axes(ax);
komma([ax axj]);
gem(fig, fmappe, 'lcoe_kappa', bredde, 9, gem_figurer);

%% Figur 6 og 7: optimalt d over jordpris x systempris (farvebånd og glidende farver)
D6 = NaN(numel(pris_akse), numel(jord_akse));
for u = 1:numel(pris_akse)
    for w = 1:numel(jord_akse)
        pp = prm;  pp.pris_Wp = pris_akse(u);  pp.c_jord = jord_akse(w);
        [~, q, er_rand] = find_opt(lcoe_model(df, Ef, W, pp));
        if ~er_rand, D6(u, w) = df(q); end
    end
end
for udgave = 1:2                                % 1: farvebånd, 2: glidende farver
    fig = figure('Name', sprintf('Optimal d: jordpris og systempris (%d)', udgave), 'Color', 'w');
    tiledlayout(1, 1, 'Padding', 'compact');
    ax = nexttile;
    if udgave == 1
        contourf(jord_akse, pris_akse, D6, niv_kontur, 'LineColor', [0.3 0.3 0.3], 'ShowText', 'on', ...
            'TextList', niv_tekst, 'LabelFormat', @kommatal, 'LabelSpacing', 300, 'HandleVisibility', 'off');
    else
        s6 = pcolor(jord_akse, pris_akse, D6);
        set(s6, 'EdgeColor', 'none', 'FaceColor', 'interp', 'HandleVisibility', 'off');
        hold on
        contour(jord_akse, pris_akse, D6, niv_tekst, 'LineColor', [0.2 0.2 0.2], 'ShowText', 'on', ...
            'LabelFormat', @kommatal, 'LabelSpacing', 300, 'HandleVisibility', 'off');
    end
    hold on
    hs = plot(prm.c_jord, prm.pris_Wp, 'p', 'LineStyle', 'none', 'MarkerEdgeColor', 'k', ...
        'MarkerFaceColor', orange, 'MarkerSize', 13);
    hw = patch(NaN, NaN, 'w', 'EdgeColor', [0.3 0.3 0.3]);      % kun til forklaringen
    colormap(ax, parula(256));  clim(niv_kontur([1 end]));
    set(ax, 'ColorScale', 'log');               % flere farver til de små d, hvor det meste af planet ligger
    cb = colorbar;  cb.Label.String = 'Optimal d [m]';  cb.Ticks = niv_tekst;
    xlabel('Jordpris c_{jord} [kr/m^2]');  ylabel('Systempris c_{Wp} [kr/Wp]');
    legend([hs hw], kt(sprintf('Egne parametre, d = %.2f m', df(j))), ...
        kt(sprintf('Optimum over %.0f m', d(end))), 'Location', 'southeast');
    set(ax, 'Layer', 'top', 'Box', 'on');
    komma([ax cb]);
    if udgave == 1
        gem(fig, fmappe, 'lcoe_kontur', bredde, 9, gem_figurer);
    else
        gem(fig, fmappe, 'lcoe_kontur_interp', bredde, 9, gem_figurer, 'image');   % glidende farver gemmes som billede
    end
end

%% Figur 8: tab, energi pr. jordareal og LCOE mod d, med begge optima
fig = figure('Name', 'Energi- og omkostningsoptimum', 'Color', 'w');
tiledlayout(3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
yv = {tab, E./(d*W), interp1(df, L0, d)};
yl = {'Årligt tab [%]', {'Energi pr. jordareal', '[kWh/(m^2 · år)]'}, 'LCOE [kr/kWh]'};
clear ax
for z = 1:3
    ax(z) = nexttile;
    plot(d(v), yv{z}(v), '-o', 'Color', blaa, 'MarkerFaceColor', 'w', 'LineWidth', lw, 'MarkerSize', ms); hold on
    xline(df(j_E), '--', 'Color', groen, 'LineWidth', lw);
    xline(df(j), '--', 'Color', orange, 'LineWidth', lw);
    ylabel(yl{z});  grid on
end
ylim(ax(3), [floor(20*min(L0))/20, 0.7]);
legend(ax(1), 'Cellemodel', kt(sprintf('Maks. energi pr. jordareal, d = %.2f m', df(j_E))), ...
    kt(sprintf('Laveste LCOE, d = %.2f m', df(j))), 'Location', 'northeast');
set(ax(1:2), 'XTickLabel', []);  xlabel(ax(3), 'Rækkeafstand d [m]');
linkaxes(ax, 'x');  xlim(ax(1), [d(1) d_maks]);
gx = gcr_akse(ax(1), L);
komma([ax gx]);
gem(fig, fmappe, 'lcoe_oversigt', bredde, 14, gem_figurer);

%% Figur 9: energi pr. jordareal mod LCOE
fig = figure('Name', 'Jordudnyttelse mod LCOE', 'Color', 'w');
tiledlayout(1, 1, 'Padding', 'compact');
ax = nexttile;
plot(Ef./(df*W), L0, '-', 'Color', blaa, 'LineWidth', lw, 'HandleVisibility', 'off'); hold on
plot(E./(d*W), interp1(df, L0, d), 'o', 'Color', blaa, 'MarkerFaceColor', 'w', 'MarkerSize', ms);
plot(Ef(j)/(df(j)*W), L_min, 'o', 'Color', orange, 'MarkerFaceColor', orange, 'MarkerSize', 6);
plot(Ef(j_E)/(df(j_E)*W), L0(j_E), 's', 'Color', groen, 'MarkerFaceColor', groen, 'MarkerSize', 6);
grid on;  box on;  ylim([floor(20*min(L0))/20, 0.7]);
xlim([floor(min(Ef./(df*W))/10)*10, ceil(max(Ef./(df*W))/10)*10 + 10]);   % plads til tekst til højre
% Teksten står på indersiden af kurven: over punktet på den flade gren (d over
% optimum), over til venstre på den stejle gren og til højre på "folden" ved små d,
% hvor kurven vender (d under d for maks. energi pr. jordareal)
[~, ip] = min(abs(d - d_pareto(:).'), [], 1);
dx = 0.012*diff(xlim);  dy = 0.025*diff(ylim);
for q = ip
    xq = E(q)/(d(q)*W);  yq = interp1(df, L0, d(q));  tq = kt(sprintf('%.1f m', d(q)));
    if d(q) <= df(j_E) + 1e-9
        text(xq + dx, yq, tq, 'FontSize', 8, 'HorizontalAlignment', 'left', 'VerticalAlignment', 'middle');
    elseif d(q) < df(j)
        text(xq - dx, yq + dy/2, tq, 'FontSize', 8, 'HorizontalAlignment', 'right', 'VerticalAlignment', 'bottom');
    else
        text(xq, yq + dy, tq, 'FontSize', 8, 'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom');
    end
end
xlabel('Energi pr. jordareal [kWh/(m^2 · år)]');  ylabel('LCOE [kr/kWh]');
legend('Simulerede d (tal = rækkeafstand)', kt(sprintf('Laveste LCOE, d = %.2f m', df(j))), ...
    kt(sprintf('Maks. energi pr. jordareal, d = %.2f m', df(j_E))), 'Location', 'northwest');
komma(ax);
gem(fig, fmappe, 'lcoe_pareto', bredde, 8, gem_figurer);

%% Figur 10: tornado for d_opt og LCOE_min
par   = {'pris_Wp', 'DV_Wp', 'c_jord', 'r', 'n'};
tekst = {'Systempris', 'D&V', 'Jordpris', 'Rente', 'Levetid'};
brug  = cellfun(@(f) prm.(f) ~= 0, par);       % parametre, der er 0, kan ikke skaleres
par = par(brug);  tekst = tekst(brug);
res = zeros(numel(par), 2, 2);                 % parameter x (-, +) x (d_opt, LCOE_min)
for m = 1:numel(par)
    for s = 1:2
        pp = prm;  pp.(par{m}) = prm.(par{m})*(1 + (2*s - 3)*tornado_pct/100);
        [Lmm, q, er_rand] = find_opt(lcoe_model(df, Ef, W, pp));
        res(m, s, :) = [df(q), Lmm];
        if er_rand, fprintf('Tornado: %s %+g %% giver optimum ved kanten.\n', tekst{m}, (2*s - 3)*tornado_pct); end
    end
end
grund = [df(j), L_min];
[~, o] = sort(abs(res(:, 2, 1) - res(:, 1, 1)));   % samme rækkefølge i begge paneler (efter d_opt)
enhed = {'Optimal d [m]', 'LCOE_{min} [kr/kWh]'};
fig = figure('Name', 'Følsomhed', 'Color', 'w');
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
clear ax
for z = 1:2
    ax(z) = nexttile;  hold on
    y = 1:numel(o);
    hm = barh(y + 0.18, res(o, 1, z), 0.35, 'BaseValue', grund(z), 'FaceColor', blaa, 'EdgeColor', 'none');
    hp = barh(y - 0.18, res(o, 2, z), 0.35, 'BaseValue', grund(z), 'FaceColor', orange, 'EdgeColor', 'none');
    xline(grund(z), 'k', 'HandleVisibility', 'off');
    spaend = max(abs(res(:, :, z) - grund(z)), [], 'all');
    xlim(grund(z) + 1.15*spaend*[-1 1]);  ylim([0.4 numel(o) + 0.6]);
    set(gca, 'YTick', y, 'YTickLabel', tekst(o));
    if z == 2, set(gca, 'YTickLabel', []); end
    grid on;  box on;  xlabel(enhed{z});
    title(kt(sprintf('Grundværdi %.3g', grund(z))), 'FontWeight', 'normal');
end
lg = legend([hm hp], sprintf('-%g %%', tornado_pct), sprintf('+%g %%', tornado_pct), 'Orientation', 'horizontal');
lg.Layout.Tile = 'south';
komma(ax);
gem(fig, fmappe, 'lcoe_tornado', bredde, 8, gem_figurer);

%% Lokale funktioner
function [Lmin, j, er_rand] = find_opt(Lv)
% Minimum og om det ligger ved kanten af det kørte interval
[Lmin, j] = min(Lv);
er_rand = j == 1 || j == numel(Lv);
end

function ax2 = gcr_akse(ax, L)
% Ekstra x-akse øverst med GCR = L/d i samme felt af tiledlayout
g = [1 0.8 0.6 0.5 0.4 0.3 0.25 0.2 0.15 0.125];
g = g(L./g >= ax.XLim(1) & L./g <= ax.XLim(2));
ax2 = axes(ax.Parent);
ax2.Layout.Tile = ax.Layout.Tile;  ax2.Layout.TileSpan = ax.Layout.TileSpan;
set(ax2, 'Color', 'none', 'XAxisLocation', 'top', 'YTick', [], 'XLim', ax.XLim, ...
    'XTick', sort(L./g), 'XTickLabel', compose('%g', sort(g, 'descend')), 'Box', 'off', ...
    'HitTest', 'off', 'PickableParts', 'none');
ax2.YAxis.Visible = 'off';
xlabel(ax2, 'GCR = L/d');
linkaxes([ax ax2], 'x');
axes(ax);                                       %#ok<LAXES> legend m.m. skal blive på hovedakserne
end

function s = kt(s)
%KT  Decimalkomma i tekst (også cellearrays).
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
        a.Ticks = a.Ticks;
        a.TickLabels = strrep(a.TickLabels, '.', ',');
        continue
    end
    for navn = {'XAxis', 'YAxis'}
        A = a.(navn{1});
        for k = 1:numel(A)
            A(k).TickValues = A(k).TickValues;   % lås tallene, før teksten låses
            A(k).TickLabels = strrep(A(k).TickLabels, '.', ',');
        end
    end
end
end

function c = sekventiel(n)
%SEKVENTIEL  n farver fra mørkeblå til lys turkis.
k = [0.05 0.11 0.35; 0.13 0.40 0.72; 0.20 0.62 0.78; 0.36 0.74 0.56];
c = interp1(linspace(0, 1, size(k, 1)), k, linspace(0, 1, max(n, 2)));
c = c(1:n, :);
end

function gem(fig, mappe, navn, bredde, hoejde, gem_den, indhold)
%GEM  Fast størrelse og PDF til rapporten (vektor, eller billede for glidende farver).
if ~gem_den, return, end
if nargin < 7, indhold = 'vector'; end
fig.Units = 'centimeters';  fig.Position(3:4) = [bredde hoejde];
if strcmp(indhold, 'image')
    exportgraphics(fig, fullfile(mappe, [navn '.pdf']), 'ContentType', 'image', 'Resolution', 300);
else
    exportgraphics(fig, fullfile(mappe, [navn '.pdf']), 'ContentType', 'vector');
end
end
