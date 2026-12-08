%% Sammenligning af de uskyggede STC-målinger mod modellen
% Indlæser flere Spire-målinger af det uskyggede REC245PE-modul og
% sammenligner hver af dem med single-diode-modellen (De Soto), evalueret
% ved den enkelte målings EGEN modultemperatur og indstråling fra filens
% hoved. Så viser afvigelserne, hvor meget hver måling afviger fra modellen
% ud over det, temperaturforskellen forklarer, og spredningen mellem
% afvigelserne er måle-til-måle-variationen.
%
% Figur 1 (samme stil som sammenlign_model_maaling.m):
%   Øverst  IV- og PV-kurverne for alle målinger (markører) med modellen ved
%           hver målings betingelser (linjer i samme farve). Tabel med
%           afvigelsen i % pr. måling og spredningen (sigma) mellem dem.
%   Nederst Delta I = I_måling - I_model for alle målepunkter i alle målinger.
% Figur 2 (vis_stc = true): Kontrol med den anden metode. Målingerne flyttes
%   til STC (25 °C, 1000 W/m^2) med IEC 60891 procedure 1 og databladets
%   temperaturkoefficienter, og lægges oven i modellen ved STC.
%
% Modellen regnes analytisk (Lambert W) med samme ligninger som
% +pv/solar_cell.ssc ved ens indstråling på alle celler (ingen bypass aktiv),
% så Simulink skal ikke køres. Parametrene er modulparametrene ved STC fra
% init_params.m. Alle hjælpefunktioner ligger nederst, så scriptet er
% selvstændigt.

%% ===================== INDSTILLINGER – RET HER =====================
datamappe = 'LabData';
filer = {'fitmaeling.csv', 'IS.csv', 'IS_efter.csv', 'REC245_STC_312.csv'};
navne = {'Måling 1',       'Måling 2', 'Måling 3',   'Måling 4'};  % i legend og tabel
flash_nr = 1;               % hvilken flash i hver fil (1 = 100 %). Ét tal eller ét pr. fil
ref_nr   = 1;               % målingen modellen er fittet til (får '(fit)' bag navnet)

% Model: modulparametre ved STC (25 °C, 1000 W/m^2) – samme som init_params.m
mdl       = struct();      % (nulstiller evt. variabel af samme navn i workspace)
mdl.IL    = 8.662874196;    % [A]
mdl.I0    = 1.5692891043e-08;% [A]  (I0_m fra init_params.m)
mdl.Eg    = 0.796877;       % [eV] effektivt båndgab (Eg_m / Eg_ref i solar_cell.ssc)
mdl.a     = 1.83324586;     % [V]  modificeret idealitetsfaktor a = Ns*n*k*T/q ved 25 °C
mdl.Rs    = 0.3796199739;   % [Ohm]
mdl.Rsh   = 296.5974308;    % [Ohm]
mdl.alpha = 0.002112;       % [A/K] temperaturkoefficient for IL (alpha_m)

% Betingelser modellen evalueres ved for hver måling
G_kilde = 'hoved';          % 'hoved' = Spires Irradiance [%]*10 (ukalibreret, men samme
                            %           referencecelle i alle målinger), 'fast' = 1000 W/m^2
T_manuel = [];              % [] = filens Module Temp. Ellers én værdi pr. fil [°C]

% Kontrolfigur med målingerne korrigeret til STC (IEC 60891, procedure 1)
vis_stc   = true;
beta_Voc  = -0.27/100*37.1; % [V/K] databladets Voc-koefficient (REC PE BLK US: -0,27 %/K af Voc = 37,1 V)
kappa     = 0;              % [Ohm/K] kurvekorrektionsfaktor (0 = ingen)

% Plot og gem
mappe       = 'LabModelFigur';
gemnavn     = 'uskyggede_maalinger_sammenligning';   % '' = gem ikke
x_lim       = [];           % [] = automatisk, ellers fx [0 40]
yI_lim      = [];
yP_lim      = [];
vis_tabel   = true;
n_markoerer = 22;           % viste markører pr. kurve pr. måling (Inf = alle)
% ====================================================================

nM = numel(filer);
navne0 = navne;                                  % uden '(fit)', til legenden
navne{ref_nr} = [navne{ref_nr} ' (fit)'];
if isscalar(flash_nr), flash_nr = repmat(flash_nr, 1, nM); end
if ~isempty(T_manuel) && isscalar(T_manuel), T_manuel = repmat(T_manuel, 1, nM); end
felter = {'Isc', 'Voc', 'Vmpp', 'Impp', 'Pmpp', 'FF'};
afv    = @(model, maal) (maal - model) ./ model * 100;

%% Indlæs målinger og regn modellen ved hver målings betingelser
for k = 1:nM
    fil = fullfile(datamappe, filer{k});
    S   = laes_spire(fil);
    if flash_nr(k) > numel(S.flash)
        error('%s indeholder kun %d flash(es), men flash_nr = %d.', filer{k}, numel(S.flash), flash_nr(k));
    end
    F  = S.flash(flash_nr(k));
    V  = F.V(:);  I = F.I(:);
    if median(I) < 0, I = -I; end                % generatorkonvention
    ok = V >= 0 & I >= 0 & isfinite(V) & isfinite(I);   % første kvadrant
    V  = V(ok);  I = I(ok);

    % Temperatur og indstråling for denne måling
    if ~isempty(T_manuel)
        T = T_manuel(k);
    elseif isfield(S.meta, 'ModuleTemp') && isnumeric(S.meta.ModuleTemp)
        T = S.meta.ModuleTemp;
    else
        error('%s har ingen "Module Temp" i hovedet – sæt T_manuel.', filer{k});
    end
    if strcmpi(G_kilde, 'hoved') && ~isnan(F.G_pct)
        G = 10*F.G_pct;
    else
        G = 1000;
    end

    p  = desoto_flyt(mdl, G, T);                 % modellen ved målingens betingelser
    Nm = model_noegletal(p);
    N  = noegletal(V, I);
    dI = I - sd_strom(V, p);                     % afvigelse i hvert målepunkt

    d = struct();                                % nulstil (navnet kan findes i workspace)
    d.navn = navne{k};  d.fil = filer{k};
    d.V = V;  d.I = I;  d.P = V.*I;  d.T = T;  d.G = G;
    d.N = N;  d.Nm = Nm;  d.p = p;  d.dI = dI;
    d.RMSE  = sqrt(mean(dI.^2));
    d.nRMSE = d.RMSE/Nm.Isc*100;
    for f = felter, d.afv.(f{1}) = afv(Nm.(f{1}), N.(f{1})); end
    if k == 1, D = d; else, D(k) = d; end
    clear d
end

%% Spredning mellem målingerne
% sigma af afvigelserne fra modellen: temperaturforskellen er taget ud via
% modellen, så det er måle-til-måle-variationen. Spænd = max - min.
A = zeros(nM, numel(felter));
for k = 1:nM, A(k, :) = cellfun(@(f) D(k).afv.(f), felter); end
sigma = std(A, 0, 1);
spaend = max(A, [], 1) - min(A, [], 1);
rmse_pct = [D.nRMSE];

%% Udskriv
fprintf('\n=== Uskyggede målinger mod De Soto-modellen ved hver målings T og G ===\n');
fprintf('%-16s%8s%9s%9s%9s%9s%9s%9s%9s%10s\n', 'Måling', 'T [°C]', 'G [W/m2]', ...
        'Isc [A]', 'Voc [V]', 'Vmp [V]', 'Imp [A]', 'Pmax [W]', 'FF [-]', 'RMSE [A]');
for k = 1:nM
    N = D(k).N;  Nm = D(k).Nm;
    fprintf('%-16s%8.2f%9.0f%9.3f%9.3f%9.3f%9.3f%9.2f%9.4f%10.4f\n', D(k).navn, D(k).T, D(k).G, ...
            N.Isc, N.Voc, N.Vmpp, N.Impp, N.Pmpp, N.FF, D(k).RMSE);
    fprintf('%-16s%8s%9s%9.3f%9.3f%9.3f%9.3f%9.2f%9.4f\n', '  model', '', '', ...
            Nm.Isc, Nm.Voc, Nm.Vmpp, Nm.Impp, Nm.Pmpp, Nm.FF);
end
fprintf('\nAfvigelse måling - model [%%]%s\n', '');
fprintf('%-16s%9s%9s%9s%9s%9s%9s%12s\n', '', 'Isc', 'Voc', 'Vmp', 'Imp', 'Pmax', 'FF', 'RMSE/Isc');
for k = 1:nM
    m = '';
    fprintf('%-16s%+9.2f%+9.2f%+9.2f%+9.2f%+9.2f%+9.2f%11.2f%%%s\n', D(k).navn, A(k, :), rmse_pct(k), m);
end
fprintf('%-16s%9.2f%9.2f%9.2f%9.2f%9.2f%9.2f\n', 'sigma', sigma);
fprintf('%-16s%9.2f%9.2f%9.2f%9.2f%9.2f%9.2f\n', 'max - min', spaend);
iandre = setdiff(1:nM, ref_nr);
if ~isempty(iandre)
    fprintf('%-16s%9.2f%9.2f%9.2f%9.2f%9.2f%9.2f\n', '|afv| andre', mean(abs(A(iandre, :)), 1));
    fprintf('  (middel af |afvigelse| for de målinger, modellen IKKE er fittet til)\n');
end

% Temperaturafhængighed af Voc: målingerne mod modellen og databladet
Tv = [D.T];
if max(Tv) - min(Tv) >= 1 && nM >= 3
    c = polyfit(Tv, arrayfun(@(d) d.N.Voc, D), 1);
    pT = [desoto_flyt(mdl, 1000, 24), desoto_flyt(mdl, 1000, 26)];
    bm = (model_noegletal(pT(2)).Voc - model_noegletal(pT(1)).Voc)/2;
    fprintf('\ndVoc/dT: målingerne %.3f V/K (ret linje, %d punkter over %.1f K), model %.3f V/K, datablad %.3f V/K\n', ...
            c(1), nM, max(Tv) - min(Tv), bm, beta_Voc);
end

%% Kontrol: målingerne korrigeret til STC (IEC 60891 procedure 1)
if vis_stc
    pS  = desoto_flyt(mdl, 1000, 25);
    NmS = model_noegletal(pS);
    C   = struct('V', {}, 'I', {}, 'P', {}, 'N', {}, 'dI', {});
    for k = 1:nM
        [V2, I2] = iec60891_p1(D(k).V, D(k).I, D(k).N.Isc, D(k).G, D(k).T, ...
                               1000, 25, mdl.alpha, beta_Voc, mdl.Rs, kappa);
        ok = V2 >= 0 & I2 >= 0;
        V2 = V2(ok);  I2 = I2(ok);
        C(k).V = V2;  C(k).I = I2;  C(k).P = V2.*I2;
        C(k).N = noegletal(V2, I2);
        C(k).dI = I2 - sd_strom(V2, pS);
    end
    AS = zeros(nM, numel(felter));
    for k = 1:nM, AS(k, :) = cellfun(@(f) afv(NmS.(f), C(k).N.(f)), felter); end
    sigmaS = std(AS, 0, 1);

    fprintf('\n=== Kontrol: målingerne korrigeret til STC (IEC 60891 proc. 1, beta = %.3f V/K) ===\n', beta_Voc);
    fprintf('%-16s%9s%9s%9s%9s%9s%9s\n', '', 'Isc', 'Voc', 'Vmp', 'Imp', 'Pmax', 'FF');
    fprintf('%-16s%9.3f%9.3f%9.3f%9.3f%9.2f%9.4f\n', 'Model STC', NmS.Isc, NmS.Voc, NmS.Vmpp, NmS.Impp, NmS.Pmpp, NmS.FF);
    for k = 1:nM
        N = C(k).N;
        fprintf('%-16s%9.3f%9.3f%9.3f%9.3f%9.2f%9.4f\n', D(k).navn, N.Isc, N.Voc, N.Vmpp, N.Impp, N.Pmpp, N.FF);
    end
    fprintf('%-16s%9.2f%9.2f%9.2f%9.2f%9.2f%9.2f   [%% af model]\n', 'sigma', sigmaS);

end

%% Figur 1: alle målinger mod modellen ved egne betingelser
farver = [0 0.4470 0.7410; 0.8500 0.3250 0.0980; 0.4660 0.6740 0.1880; 0.4940 0.1840 0.5560;
          0.3010 0.7450 0.9330; 0.6350 0.0780 0.1840; 0.9290 0.6940 0.1250];
mrk    = {'o', 's', '^', 'd', 'v', 'p', 'h'};
farve  = @(k) farver(mod(k - 1, size(farver, 1)) + 1, :);
mark   = @(k) mrk{mod(k - 1, numel(mrk)) + 1};

Vmax = max(arrayfun(@(d) max([d.N.Voc d.Nm.Voc]), D));
Imax = max(arrayfun(@(d) max(d.I), D));
Pmax = max(arrayfun(@(d) max([d.P; d.Nm.Pmpp]), D));
[xl, yI, yP, nt] = akser(Vmax, Imax, Pmax, x_lim, yI_lim, yP_lim);
Vgrid = linspace(0, xl(2), 600)';

etiket = cell(1, nM);
for k = 1:nM
    if k == ref_nr
        etiket{k} = sprintf('%s (fit, %.1f °C)', navne0{k}, D(k).T);
    else
        etiket{k} = sprintf('%s (%.1f °C)', navne0{k}, D(k).T);
    end
end
alle_dI = vertcat(D.dI);

[fig1, ax, axa, pos] = layout(14, 6.8, 2.6);

% Normaliserede koordinater til placering af legend og tabel
nx = @(v) (v - xl(1))/diff(xl);
nI = @(i) (i - yI(1))/diff(yI);
nP = @(p) (p - yP(1))/diff(yP);
ar = (14 - 1.6 - 1.7)/6.8;
xy = zeros(0, 2);
hL = gobjects(1, nM);
for k = 1:nM
    d  = D(k);  c = farve(k);
    Im = sd_strom(Vgrid, d.p);  m = Im >= 0;
    if isinf(n_markoerer)
        iI = 1:numel(d.V);  iP = iI;
    else
        iI = jaevn(nx(d.V), nI(d.I), n_markoerer, ar);
        iP = jaevn(nx(d.V), nP(d.P), n_markoerer, ar);
    end
    mk = {'LineStyle', 'none', 'Marker', mark(k), 'MarkerSize', 4, 'LineWidth', 0.8, ...
          'MarkerFaceColor', 'none', 'Color', c};

    yyaxis(ax, 'left');  hold(ax, 'on')
    plot(ax, d.V, d.I, mk{:}, 'MarkerIndices', iI, 'HandleVisibility', 'off');
    plot(ax, Vgrid(m), Im(m), '-', 'Color', c, 'LineWidth', 1.0, 'HandleVisibility', 'off');
    yyaxis(ax, 'right'); hold(ax, 'on')
    plot(ax, d.V, d.P, mk{:}, 'MarkerIndices', iP, 'HandleVisibility', 'off');
    plot(ax, Vgrid(m), Vgrid(m).*Im(m), '-', 'Color', c, 'LineWidth', 1.0, 'HandleVisibility', 'off');
    hL(k) = plot(ax, NaN, NaN, '-', 'Marker', mark(k), 'MarkerSize', 4, 'Color', c, 'LineWidth', 1.0);

    xy = [xy; nx(d.V) nI(d.I); nx(d.V) nP(d.P)]; %#ok<AGROW>
end
yyaxis(ax, 'left');   ylabel(ax, 'Strøm I [A]')
yyaxis(ax, 'right');  ylabel(ax, 'Effekt P [W]')
saet_akser(ax, xl, yI, yP, nt, [0 0 0], [0 0 0])
set(ax, 'XTickLabel', [])

% Mærk kurverne I og P, så farverne kan bruges til målingerne
yyaxis(ax, 'left')
text(ax, 0.02*diff(xl), D(1).N.Isc + 0.045*diff(yI), 'I(V)', 'FontSize', 8, 'FontAngle', 'italic')
yyaxis(ax, 'right')
text(ax, D(1).N.Vmpp - 0.07*diff(xl), D(1).N.Pmpp + 0.03*diff(yP), 'P(V)', 'FontSize', 8, ...
     'FontAngle', 'italic', 'HorizontalAlignment', 'right')

lg = legend(ax, hL, etiket, 'FontSize', 8, 'AutoUpdate', 'off');
title(lg, 'Linje = model, markør = måling', 'FontSize', 7, 'FontWeight', 'normal');
R  = placer(lg, ax, xy, zeros(0, 4));

if vis_tabel
    w = max(10, max(cellfun(@numel, navne)) + 1);
    hd = sprintf(['%-' num2str(w) 's%7s%7s%7s%7s%7s'], 'Afv. [%]', 'Isc', 'Voc', 'Pmax', 'FF', 'RMSE');
    tekst = {hd};
    for k = 1:nM
        tekst{end+1} = sprintf(['%-' num2str(w) 's%+7.2f%+7.2f%+7.2f%+7.2f%7.2f'], D(k).navn, ...
            A(k, 1), A(k, 2), A(k, 5), A(k, 6), rmse_pct(k)); %#ok<SAGROW>
    end
    tekst{end+1} = sprintf(['%-' num2str(w) 's%7.2f%7.2f%7.2f%7.2f'], ...
        sprintf('σ (n=%d)', nM), sigma(1), sigma(2), sigma(5), sigma(6));
    tb = text(ax, 0, 0, tekst, 'Units', 'normalized', 'VerticalAlignment', 'bottom', ...
        'Interpreter', 'none', 'FontName', 'FixedWidth', 'FontSize', 7.5, ...
        'BackgroundColor', 'w', 'EdgeColor', [0.6 0.6 0.6], 'Margin', 3);
    placer(tb, ax, xy, R);
end
hold(ax, 'off')

% Afvigelsespanel
residualpanel(axa, D, xl, ax.XTick, alle_dI, farve, mark, '\DeltaI [A]')
try, linkaxes([ax axa], 'x'); catch, end

%% Figur 2: målingerne korrigeret til STC (kontrol)
if vis_stc
    [xl2, yI2, yP2, nt2] = akser(max([arrayfun(@(c) c.N.Voc, C) NmS.Voc]), ...
        max(arrayfun(@(c) max(c.I), C)), max(arrayfun(@(c) max(c.P), C)), x_lim, yI_lim, yP_lim);
    [fig2, bx, bxa] = layout(14, 6.8, 2.6);
    Im = sd_strom(Vgrid, pS);  m = Im >= 0;
    nx2 = @(v) (v - xl2(1))/diff(xl2);
    nI2 = @(i) (i - yI2(1))/diff(yI2);
    nP2 = @(p) (p - yP2(1))/diff(yP2);
    xy2 = [nx2(Vgrid(m)) nI2(Im(m)); nx2(Vgrid(m)) nP2(Vgrid(m).*Im(m))];
    yyaxis(bx, 'left');   hold(bx, 'on')
    hM = plot(bx, Vgrid(m), Im(m), '-', 'Color', [0.2 0.2 0.2], 'LineWidth', 1.3);
    yyaxis(bx, 'right');  hold(bx, 'on')
    plot(bx, Vgrid(m), Vgrid(m).*Im(m), '-', 'Color', [0.2 0.2 0.2], 'LineWidth', 1.3, 'HandleVisibility', 'off');
    hC = gobjects(1, nM);
    for k = 1:nM
        c  = farve(k);
        iI = jaevn(nx2(C(k).V), nI2(C(k).I), n_markoerer, ar);
        iP = jaevn(nx2(C(k).V), nP2(C(k).P), n_markoerer, ar);
        mk = {'LineStyle', 'none', 'Marker', mark(k), 'MarkerSize', 4, 'LineWidth', 0.8, ...
              'MarkerFaceColor', 'none', 'Color', c};
        yyaxis(bx, 'left');
        hC(k) = plot(bx, C(k).V, C(k).I, mk{:}, 'MarkerIndices', iI);
        yyaxis(bx, 'right');
        plot(bx, C(k).V, C(k).P, mk{:}, 'MarkerIndices', iP, 'HandleVisibility', 'off');
        xy2 = [xy2; nx2(C(k).V) nI2(C(k).I); nx2(C(k).V) nP2(C(k).P)]; %#ok<AGROW>
    end
    yyaxis(bx, 'left');   ylabel(bx, 'Strøm I [A]')
    yyaxis(bx, 'right');  ylabel(bx, 'Effekt P [W]')
    saet_akser(bx, xl2, yI2, yP2, nt2, [0 0 0], [0 0 0])
    set(bx, 'XTickLabel', [])
    lg2 = legend(bx, [hM hC], [{'Model, STC'}, navne], 'FontSize', 8, 'AutoUpdate', 'off');
    R2  = placer(lg2, bx, xy2, zeros(0, 4));
    if vis_tabel
        w = max(10, max(cellfun(@numel, navne)) + 1);
        tekst = {sprintf(['%-' num2str(w) 's%7s%7s%7s%7s'], 'STC', 'Isc', 'Voc', 'Pmax', 'FF')};
        tekst{end+1} = sprintf(['%-' num2str(w) 's%7.2f%7.2f%7.1f%7.3f'], 'Model', NmS.Isc, NmS.Voc, NmS.Pmpp, NmS.FF);
        for k = 1:nM
            N = C(k).N;
            tekst{end+1} = sprintf(['%-' num2str(w) 's%7.2f%7.2f%7.1f%7.3f'], D(k).navn, N.Isc, N.Voc, N.Pmpp, N.FF); %#ok<SAGROW>
        end
        tekst{end+1} = sprintf(['%-' num2str(w) 's%6.2f%%%6.2f%%%6.2f%%%6.2f%%'], 'σ', sigmaS([1 2 5 6]));
        tb2 = text(bx, 0, 0, tekst, 'Units', 'normalized', 'VerticalAlignment', 'bottom', ...
            'Interpreter', 'none', 'FontName', 'FixedWidth', 'FontSize', 7.5, ...
            'BackgroundColor', 'w', 'EdgeColor', [0.6 0.6 0.6], 'Margin', 3);
        placer(tb2, bx, xy2, R2);
    end
    hold(bx, 'off')
    residualpanel(bxa, C, xl2, bx.XTick, vertcat(C.dI), farve, mark, '\DeltaI_{STC} [A]')
    try, linkaxes([bx bxa], 'x'); catch, end
end

%% Gem
res = struct('D', {D}, 'felter', {felter}, 'afv_pct', A, 'sigma_pct', sigma, ...
             'spaend_pct', spaend, 'nRMSE_pct', rmse_pct, 'model_STC', mdl);
if vis_stc, res.stc = C; res.stc_afv_pct = AS; res.stc_sigma_pct = sigmaS; end
if ~isempty(gemnavn)
    if ~isfolder(mappe), mkdir(mappe); end
    g = fullfile(mappe, gemnavn);
    exportgraphics(fig1, [g '.pdf'], 'ContentType', 'vector');
    savefig(fig1, [g '.fig']);
    if vis_stc
        exportgraphics(fig2, [g '_STC.pdf'], 'ContentType', 'vector');
        savefig(fig2, [g '_STC.fig']);
    end
    tab = array2table([[D.T]' [D.G]' A rmse_pct'], 'RowNames', navne, 'VariableNames', ...
        [{'T_C', 'G_Wm2'}, strcat('afv_', felter, '_pct'), {'RMSE_pct_af_Isc'}]);
    writetable(tab, [g '.csv'], 'WriteRowNames', true);
    save([g '.mat'], 'res');
    fprintf('\nGemt: %s.pdf/.fig/.csv/.mat%s\n', g, repmat(' og _STC.pdf/.fig', 1, vis_stc));
end


%% ======================= LOKALE FUNKTIONER =======================
function [fig, ax, axa, pos] = layout(B, hh, ha)
% Hovedplot øverst og afvigelsespanel nederst med samme bredde (cm).
ml = 1.6;  mr = 1.7;  mb = 1.2;  mt = 0.3;  gap = 0.25;
H   = mb + ha + gap + hh + mt;
fig = figure('Units', 'centimeters', 'Position', [2 2 B H], 'Color', 'w');
pos = @(y, h) [ml/B, y/H, (B - ml - mr)/B, h/H];
ax  = axes(fig, 'Position', pos(mb + ha + gap, hh));
axa = axes(fig, 'Position', pos(mb, ha));
end

function residualpanel(axa, D, xl, xt, alle, farve, mark, ylab)
% Delta I for alle målinger, én farve pr. måling. Symmetrisk skala ud fra
% 99 %-fraktilen, så få spidser ved Voc ikke presser resten flade.
plot(axa, xl, [0 0], '-', 'Color', [0.35 0.35 0.35], 'LineWidth', 0.8, 'HandleVisibility', 'off')
hold(axa, 'on')
for k = 1:numel(D)
    plot(axa, D(k).V, D(k).dI, '.', 'Color', farve(k), 'MarkerSize', 4);
end
hold(axa, 'off')
a = sort(abs(alle(isfinite(alle))));
r = 1.15*a(max(1, ceil(0.99*numel(a))));
if ~(r > 0), r = 1e-3; end
s = paent(r/2);   lim = s*ceil(r/s);
ylim(axa, [-lim lim]);   yticks(axa, -lim:s:lim)
xlim(axa, xl);           xticks(axa, xt)
ylabel(axa, ylab)
xlabel(axa, 'Spænding V [V]')
axa.FontSize = 9;
grid(axa, 'on');  box(axa, 'on')
end

function p2 = desoto_flyt(p, G, T)
% Modulparametre ved STC -> ved G [W/m^2] og T [°C]. Samme relationer som
% +pv/solar_cell.ssc (De Soto et al. 2006), med Eg = p.Eg*(1 - 0.0002677*(T - 25)).
kB = 8.617333262e-5;  Tr = 298.15;  TK = T + 273.15;
Eg = @(t) p.Eg*(1 - 0.0002677*(t - 298.15));
p2     = p;
p2.IL  = G/1000*(p.IL + p.alpha*(TK - Tr));
p2.a   = p.a*TK/Tr;
p2.I0  = p.I0*(TK/Tr)^3*exp((Eg(Tr)/Tr - Eg(TK)/TK)/kB);
p2.Rsh = p.Rsh*1000/G;
p2.G   = G;  p2.T = T;
end

function I = sd_strom(V, p)
% I = IL - I0*(exp((V + I*Rs)/a) - 1) - (V + I*Rs)/Rsh, løst eksplicit med
% Lambert W (Jain & Kapoor 2004) i log-rum, så exp ikke løber over.
IL = p.IL;  I0 = p.I0;  Rs = p.Rs;  Rsh = p.Rsh;  a = p.a;
logtheta = log(Rs*Rsh*I0/(a*(Rs + Rsh))) + Rsh*(Rs*(IL + I0) + V)/(a*(Rs + Rsh));
I = (Rsh*(IL + I0) - V)/(Rs + Rsh) - (a/Rs)*lambertw_exp(logtheta);
end

function w = lambertw_exp(x)
% w = W(exp(x)) for reelle x: Newton på w + log(w) = x.
w = zeros(size(x));
neg = x < -30;  w(neg) = exp(x(neg));
xi = x(~neg);
w0 = exp(xi);
m = xi >= 0 & xi < 1;  w0(m) = 0.5671 + 0.4329*xi(m);
m = xi >= 1;           w0(m) = xi(m) - log(xi(m));
for k = 1:60
    w1 = w0.*(1 + xi - log(w0))./(1 + w0);
    if max(abs(w1 - w0)./w1) < 1e-15, w0 = w1; break; end
    w0 = w1;
end
w(~neg) = w0;
end

function M = model_noegletal(p)
% Modellens nøgletal regnet præcist (ingen målestøj at dæmpe).
M.Isc  = sd_strom(0, p);
M.Voc  = fzero(@(v) sd_strom(v, p), [0, 1.2*p.a*log(p.IL/p.I0 + 1)]);
[Vm, Pn] = fminbnd(@(v) -v*sd_strom(v, p), 0, M.Voc, optimset('TolX', 1e-9));
M.Vmpp = Vm;  M.Pmpp = -Pn;  M.Impp = M.Pmpp/M.Vmpp;
M.FF   = M.Pmpp/(M.Isc*M.Voc);
end

function [V2, I2] = iec60891_p1(V1, I1, Isc1, G1, T1, G2, T2, alpha, beta, Rs, kappa)
% IEC 60891 procedure 1: flytter en målt IV-kurve fra (G1, T1) til (G2, T2).
% alpha [A/K] og beta [V/K] er absolutte koefficienter, Rs [Ohm] modulets
% interne serieresistans og kappa [Ohm/K] kurvekorrektionsfaktoren.
I2 = I1 + Isc1*(G2/G1 - 1) + alpha*(T2 - T1);
V2 = V1 - Rs*(I2 - I1) - kappa*I2*(T2 - T1) + beta*(T2 - T1);
end

function idx = jaevn(xn, yn, n, ar)
%JAEVN  n indeks med lige stor afstand langs kurven, som den ser ud på skærmen.
if isinf(n), idx = 1:numel(xn); return; end
s = [0; cumsum(hypot(diff(xn)*ar, diff(yn)))];
if s(end) == 0, idx = 1; return; end
[~, idx] = min(abs(s - linspace(0, s(end), n)), [], 1);
idx = unique(idx);
end

function S = laes_spire(fil)
%LAES_SPIRE  Indlæser en CSV-eksport fra Spire-solsimulatoren (som i
%   sammenlign_model_maaling.m). S.meta: hovedfelter, S.flash(k): .V, .I,
%   .refcelle, .lampeI, .G_pct, .hoved.
linjer = splitlines(fileread(fil));
meta   = struct();
blokke = struct('navn', {}, 'kolonner', {}, 'data', {});
aktiv  = 0;
for k = 1:numel(linjer)
    l = strtrim(linjer{k});
    if isempty(l), aktiv = 0; continue; end
    p = strtrim(strsplit(l, ','));
    if numel(p) < 2, continue; end
    a = str2double(p{1});  b = str2double(p{2});
    if endsWith(p{1}, ':') && endsWith(p{2}, ':')            % blokoverskrift
        blokke(end+1) = struct('navn', erase(p{1}, ':'), ...
            'kolonner', {{erase(p{1}, ':'), erase(p{2}, ':')}}, 'data', zeros(0, 2)); %#ok<AGROW>
        aktiv = numel(blokke);
    elseif ~isnan(a) && ~isnan(b) && aktiv > 0                % datalinje
        blokke(aktiv).data(end+1, :) = [a b];
    elseif endsWith(p{1}, ':')                                % hovedfelt
        navn = matlab.lang.makeValidName(erase(p{1}, ':'));
        navn = matlab.lang.makeUniqueStrings(navn, fieldnames(meta));
        if ~isnan(b), meta.(navn) = b; else, meta.(navn) = p{2}; end
        aktiv = 0;
    end
end
navne = {blokke.navn};
iv    = find(startsWith(navne, 'Voltage'));
flash = struct('V', {}, 'I', {}, 'refcelle', {}, 'lampeI', {}, 'G_pct', {}, 'hoved', {});
for j = iv
    s  = erase(navne{j}, 'Voltage');
    D  = blokke(j).data;
    rc = find(strcmp(navne, ['Ref Cell' s]), 1);
    R  = nan(size(D));
    if ~isempty(rc) && size(blokke(rc).data, 1) == size(D, 1)
        R = blokke(rc).data;
    end
    [V, o] = sort(D(:, 1));
    f.V        = V;
    f.I        = D(o, 2);
    f.refcelle = R(o, 1);
    f.lampeI   = R(o, 2);
    f.G_pct    = hent(meta, ['Irradiance' s]);
    f.hoved    = struct('Voc', hent(meta, ['Voc' s]), 'Isc', hent(meta, ['Isc' s]), ...
        'Pmax', hent(meta, ['Pmax' s]), 'Vpm', hent(meta, ['Vpm' s]), ...
        'Ipm', hent(meta, ['Ipm' s]), 'FF', hent(meta, ['FillFactor' s]));
    flash(end+1) = f; %#ok<AGROW>
end
S = struct('meta', meta, 'flash', flash, 'blokke', blokke);
end

function v = hent(meta, navn)
if isfield(meta, navn) && isnumeric(meta.(navn)), v = meta.(navn); else, v = NaN; end
end

function [xl, yI, yP, n] = akser(Vmax, Imax, Pmax, x_lim, yI_lim, yP_lim)
%AKSER  Automatiske aksegrænser med flugtende gitter på begge y-akser.
luft = 1.12;
if isempty(x_lim)
    s  = paent(Vmax*1.02/8);
    xl = [0 s*ceil(Vmax*1.02/s)];
else
    xl = x_lim;
end
bedst = inf;
for k = 4:7
    sI = paent(Imax*luft/k);  sP = paent(Pmax*luft/k);
    spild = sI*k/(Imax*luft) + sP*k/(Pmax*luft);
    if spild < bedst - 1e-9
        bedst = spild;  n = k;  yI = [0 sI*k];  yP = [0 sP*k];
    end
end
if ~isempty(yI_lim), yI = yI_lim; end
if ~isempty(yP_lim), yP = yP_lim; end
if ~isempty(yI_lim) || ~isempty(yP_lim)
    n = NaN;
    for k = 4:8
        if er_paen(diff(yI)/k) && er_paen(diff(yP)/k), n = k; break; end
    end
end
end

function s = paent(x)
e = 10^floor(log10(x));
k = [1 2 2.5 5 10];
s = k(find(k*e >= x*(1 - 1e-9), 1))*e;
end

function ok = er_paen(x)
ok = abs(paent(x) - x) < 1e-9*x;
end

function saet_akser(ax, xl, yI, yP, n, cI, cP)
yyaxis(ax, 'left');   ylim(ax, yI);
if ~isnan(n), yticks(ax, linspace(yI(1), yI(2), n + 1)); end
yyaxis(ax, 'right');  ylim(ax, yP);
if ~isnan(n), yticks(ax, linspace(yP(1), yP(2), n + 1)); end
xlim(ax, xl);
ax.YAxis(1).Color = cI;  ax.YAxis(2).Color = cP;
ax.FontSize = 9;
grid(ax, 'on');  box(ax, 'on');
end

function rekt = placer(h, ax, xy, optaget)
%PLACER  Flytter en legend eller tekstboks derhen, hvor den dækker færrest
%   datapunkter og ikke overlapper allerede placerede objekter.
drawnow
pad  = 0.015;
erLg = isa(h, 'matlab.graphics.illustration.Legend');
ap   = ax.Position;
if erLg
    h.Units = 'normalized';
    lp = h.Position;
    b  = lp(3)/ap(3);  hh = lp(4)/ap(4);
else
    e  = h.Extent;
    b  = e(3);  hh = e(4);
end
xs = pad:0.01:(1 - b - pad);
ys = pad:0.01:(1 - hh - pad);
if isempty(xs) || isempty(ys)
    rekt = zeros(0, 4);  return
end
bedst = inf;  xb = xs(1);  yb = ys(end);
for x = xs
    ix = xy(:, 1) > x - pad & xy(:, 1) < x + b + pad;
    for y = ys
        c = nnz(ix & xy(:, 2) > y - pad & xy(:, 2) < y + hh + pad);
        for k = 1:size(optaget, 1)
            o  = optaget(k, :);
            ox = max(0, min(x + b, o(1) + o(3)) - max(x, o(1)));
            oy = max(0, min(y + hh, o(2) + o(4)) - max(y, o(2)));
            c  = c + 1e4*ox*oy;
        end
        c = c + 0.5*min([x, 1 - x - b, y, 1 - y - hh]);
        if c < bedst, bedst = c;  xb = x;  yb = y; end
    end
end
if erLg
    h.Position = [ap(1) + xb*ap(3), ap(2) + yb*ap(4), lp(3), lp(4)];
else
    h.Position(1:2) = h.Position(1:2) + [xb yb] - e(1:2);
end
rekt = [xb yb b hh];
end

function N = noegletal(V, I)
%NOEGLETAL  Isc, Voc, Vmpp, Impp, Pmpp og FF for en målt IV-kurve (samme
%   metode som iv_noegletal.m). Lokale fit dæmper støjen.
[V, k] = sort(V(:));  I = I(k);  I = I(:);
j = find(I(1:end-1) > 0 & I(2:end) <= 0, 1);
if isempty(j)
    m = I < 0.10*max(I) & V > 0.5*max(V);
    c = polyfit(I(m), V(m), 1);   Voc0 = c(2);
else
    Voc0 = V(j) - I(j)*(V(j+1) - V(j))/(I(j+1) - I(j));
end
m = abs(I) < 0.10*max(I) & V > 0.5*Voc0;
if nnz(m) >= 3
    c = polyfit(I(m), V(m), 1);   N.Voc = c(2);
else
    N.Voc = Voc0;
end
m = V >= -0.05*N.Voc & V < 0.10*N.Voc;
if nnz(m) >= 3
    c = polyfit(V(m), I(m), 1);   N.Isc = c(2);
else
    N.Isc = interp1(V, I, 0, 'linear', 'extrap');
end
P = V.*I;
[Pmax, k] = max(P);
m = abs(V - V(k)) < 0.04*N.Voc;
N.Vmpp = V(k);  N.Pmpp = Pmax;
if nnz(m) >= 6
    dv = V(m) - V(k);
    [c, ~, mu] = polyfit(dv, P(m), 3);
    x = linspace(min(dv), max(dv), 4001);
    [N.Pmpp, j] = max(polyval(c, x, [], mu));
    N.Vmpp = V(k) + x(j);
end
N.Impp = N.Pmpp/N.Vmpp;
N.FF   = N.Pmpp/(N.Isc*N.Voc);
end
