%% SWEEP_ANALYSE  Udvidet efterbehandling af sweep_raekkeafstand (ingen nye simuleringer).
% Bruger de gemte filer i Resultater/ (Pmax-serien og årlig indstråling pr.
% celle) og genskaber indstrålingen pr. celle og skyggen for hvert tidsskridt
% med celle_indstraaling.m, som bruger samme formler som solpos.slx. At
% genberegningen passer, tjekkes mod den gemte årlige indstråling.
% Orientering og hældning tages fra init_params, ligesom i sweepet.
%
% Figurer:
%   1  Maksimal skyggehøjde h_s/L mod d
%   2  Skyggekort (dag x tid på døgnet) af h_s/L for én d
%   3  Heatmaps d x uge: skyggetab og kWh/m^2 jord
%   4  Heatmap dag x tid på døgnet: tabt effekt for én d
%   5  Tab og kWh/m^2 jord mod d: cellemodel og simple modeller
%   6  Månedligt tab for udvalgte d
%   7  Tab mod solhøjde
%   8  Dagsprofil af Pmax en vinterdag
%   9  Årlig indstråling pr. celle (i % af referencen) som billede af modulet
%  10  Skyggetimer pr. år mod d

%% Indstillinger
d_vis  = [1.0 1.8 2.6 3.4];   % rækkeafstande til figur 6-9 (nærmeste kørte bruges)
d_kort = 1.8;                 % rækkeafstand til figur 2 og 4
G_min  = 50;                  % [W/m^2] direkte normalstråling, før skygge "tæller"
dag_vinter = 355;             % 21. december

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
ik = find(abs(d - d_kort) == min(abs(d - d_kort)), 1);      % kørslen til figur 2 og 4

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
    if k == ik + 1
        kort_hs = reshape(hsL, n_dag, 365);           % til figur 2
        kort_hs(reshape(~(a_s > 0 & Gbn_t > 0), n_dag, 365)) = NaN;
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

% Kørsler til figur 6-9: nærmeste kørte d
[~, iv] = min(abs(d - d_vis(:).'), [], 1);  iv = unique(iv);
navn = [{'Uskygget'}, arrayfun(@(x) sprintf('d = %.1f m', x), d(iv).', 'UniformOutput', false)];

%% Figur 1: maksimal skyggehøjde
figure('Name', 'Maksimal skyggehøjde');
plot(d, hs_middag(2:end), '-o', d, hs_max(2:end), '--s'); grid on
ylim([0 1]); xlabel('Rækkeafstand d [m]'); ylabel('h_s/L');
legend('Ved middag 21. december', sprintf('Største i året med G_{bn} > %g W/m^2', G_min), ...
    'Location', 'northeast');

%% Figur 2: skyggekort for én d
figure('Name', sprintf('Skyggekort, d = %.1f m', d(ik)));
imagesc(1:365, time_akse, kort_hs, 'AlphaData', ~isnan(kort_hs));
axis xy; colorbar; clim([0 1]);
xlabel('Dag i året'); ylabel('Normaltid (UTC+1) [h]');
title(sprintf('h_s/L, d = %.1f m (hvid: ingen direkte sol)', d(ik)));

%% Figur 3: heatmaps d x uge
E_uge = zeros(nd + 1, 52);
for k = 1:nd + 1
    E_uge(k, :) = accumarray(uge, Pm(:, k), [52 1]).'*dt/3.6e6;
end
tab_uge = 100*(1 - E_uge(2:end, :)./E_uge(1, :));
figure('Name', 'Tab og energi over året');
tiledlayout(2, 1);
nexttile
imagesc(1:52, 1:nd, tab_uge); axis xy; colorbar
yticks(1:nd); yticklabels(compose('%.1f', d)); ylabel('d [m]');
title('Skyggetab pr. uge [%]');
nexttile
imagesc(1:52, 1:nd, E_uge(2:end, :)./(d.*W)); axis xy; colorbar
yticks(1:nd); yticklabels(compose('%.1f', d)); ylabel('d [m]'); xlabel('Uge');
title('Energi pr. jordareal pr. uge [kWh/m^2]');

%% Figur 4: tabt effekt over døgnet og året for én d
dP = reshape(Pref - Pm(:, ik + 1), n_dag, 365);
figure('Name', sprintf('Tabt effekt, d = %.1f m', d(ik)));
imagesc(1:365, time_akse, dP); axis xy; colorbar
xlabel('Dag i året'); ylabel('Normaltid (UTC+1) [h]');
title(sprintf('P_{uskygget} - P_{max} [W], d = %.1f m', d(ik)));

%% Figur 5: cellemodel mod simple modeller
figure('Name', 'Cellemodel og simple modeller');
tiledlayout(2, 1);
nexttile
plot(d, tab, '-o', d, tab_lin, '--s', d, tab_del, ':^', d, tab - tab_H, '-.x'); grid on
ylabel('Tab [%]');
legend('Cellemodel', 'Lineær (indstråling)', 'Delstreng tabt ved skygge', 'Mismatch (cellemodel - indstråling)');
nexttile
plot(d, E_jord, '-o', d, E_jord_lin, '--s', d, E_jord_del, ':^'); grid on
xlabel('Rækkeafstand d [m]'); ylabel('kWh/(m^2 jord · år)');
legend('Cellemodel', 'Lineær', 'Delstreng');

%% Figur 6: månedligt tab
E_mdr = zeros(12, nd + 1);
for k = 1:nd + 1
    E_mdr(:, k) = accumarray(mdr, Pm(:, k), [12 1])*dt/3.6e6;
end
figure('Name', 'Månedligt tab');
bar(1:12, 100*(1 - E_mdr(:, iv + 1)./E_mdr(:, 1))); grid on
xticks(1:12); xticklabels({'jan', 'feb', 'mar', 'apr', 'maj', 'jun', 'jul', 'aug', 'sep', 'okt', 'nov', 'dec'});
ylabel('Tab [%]'); legend(navn(2:end));

%% Figur 7: tab mod solhøjde
kant = 0:5:60;  bin = discretize(a_s, kant);  ib = ~isnan(bin);
figure('Name', 'Tab mod solhøjde');
hold on
for j = iv(:).'
    S  = accumarray(bin(ib), Pm(ib, j + 1), [numel(kant) - 1 1]);
    S0 = accumarray(bin(ib), Pref(ib),      [numel(kant) - 1 1]);
    plot(kant(1:end - 1) + 2.5, 100*(1 - S./S0), '-o');
end
grid on; xlabel('Solhøjde \alpha_s [°]'); ylabel('Tab [%]'); legend(navn(2:end));

%% Figur 8: dagsprofil en vinterdag
i8 = find(dag == dag_vinter);
figure('Name', 'Pmax en vinterdag');
plot(mod(tl(i8), 86400)/3600, Pm(i8, [1, iv(:).' + 1])); grid on
xlabel('Normaltid (UTC+1) [h]'); ylabel('P_{max} [W]');
title('21. december'); legend(navn);

%% Figur 9: årlig indstråling pr. celle som billede af modulet
% Lodret: lag langs hældningen (1 = nederst). Vandret: position langs rækken.
[~, geo_v] = skygge_parametre('d', d(1), opt{:});
if strcmp(orientering, 'landskab'), vandret = geo_v.rk; else, vandret = geo_v.kol; end
idx = sub2ind([max(geo_v.lag), max(vandret)], geo_v.lag, vandret);
figure('Name', 'Indstråling pr. celle');
tiledlayout(1, numel(iv));
for j = iv(:).'
    nexttile
    B = NaN(max(geo_v.lag), max(vandret));
    B(idx) = 100*R(j).H_celle./ref.H_celle;
    imagesc(B); axis xy image; clim([min(100*R(1).H_celle./ref.H_celle) 100]);
    title(sprintf('d = %.1f m', d(j))); xlabel('Langs rækken'); ylabel('Lag');
end
cb = colorbar; cb.Layout.Tile = 'east'; cb.Label.String = 'H i % af uskygget';

%% Figur 10: skyggetimer pr. år
figure('Name', 'Skyggetimer');
plot(d, t_skygge(2:end), '-o', d, t_skygge_geo(2:end), '--s'); grid on
xlabel('Rækkeafstand d [m]'); ylabel('Timer pr. år');
legend(sprintf('Skygge og G_{bn} > %g W/m^2', G_min), 'Skygge med solen over horisonten');
