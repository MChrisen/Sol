%% Sammenligning af model og Spire-måling – IV- og PV-kurve oven i hinanden
% Indlæser modeldata (.mat fra iv_pv_model_figur.m) og en CSV-eksport fra
% Spire-solsimulatoren, tegner dem i samme stil som modelfiguren og gemmer
% som .pdf og .fig. Alle hjælpefunktioner (bl.a. laes_spire) ligger nederst,
% så scriptet er selvstændigt.
%
% Figuren har to paneler med fælles spændingsakse:
%   Øverst  IV- og PV-kurven. I er blå og P orange. Modellen er en linje,
%           målingen er hule cirkler – et udsnit jævnt fordelt langs kurven,
%           så de ikke smelter sammen til et bånd, når de følger modellen.
%   Nederst Afvigelsen I_måling - I_model for ALLE målepunkter. Her ses de
%           forskelle, der er for små til at skelne i overlejringen.
% Akserne skaleres automatisk med flugtende gitter, og legend og tabel
% placeres, hvor de dækker mindst.

%% ===================== INDSTILLINGER – RET HER =====================
modelnavn = 'MLT_3delstrenge_G250-750-500_T25_model';    % uden endelse, som iv_pv_model_figur.m navngav den
spirefil  = fullfile('LabData', 'MLT_3delstrenge_G250-750-500_maaling.csv');
flash_nr  = 1;              % hvilken flash i filen (MCMode giver op til 3)
maalenavn = 'Spire';        % betegnelse for målingen i legenden

mappe     = 'LabModelFigur';                              % model-.mat ligger her, figur gemmes her
gemnavn   = [erase(modelnavn, '_model') '_sammenligning']; % '' = gem ikke

% Plot
x_lim       = [];           % [] = automatisk, ellers fx [0 40]
yI_lim      = [];           % [] = automatisk, ellers fx [0 10]
yP_lim      = [];           % [] = automatisk, ellers fx [0 250]
vis_tabel   = true;         % tabel med nøgletal i figuren
vis_afv     = true;         % panel under figuren med afvigelsen I_måling - I_model
n_markoerer = 35;           % viste målemarkører pr. kurve i hovedplottet (Inf = alle)
% ====================================================================

%% Indlæs model
modelmat = fullfile(mappe, [modelnavn '.mat']);
M = load(modelmat);
if isfield(M, 'resultat'), M = M.resultat; end   % nye filer: alt samlet i structen 'resultat'
T_model = NaN;
if isfield(M, 'T'), T_model = M.T; elseif isfield(M, 'T_sim'), T_model = M.T_sim; end
M.V = M.V(:);  M.I = M.I(:);  M.P = M.P(:);
if isfield(M, 'Voc')                              % nøgletal gemt af den nye version
    Nm = struct('Isc', M.Isc, 'Voc', M.Voc, 'Vmpp', M.Vmp, 'Impp', M.Imp, ...
                'Pmpp', M.Pmax, 'FF', M.FF);
else
    Nm = noegletal(M.V, M.I);
end

%% Indlæs måling
S = laes_spire(spirefil);
if flash_nr > numel(S.flash)
    error('Filen indeholder kun %d flash(es), men flash_nr = %d.', numel(S.flash), flash_nr);
end
F  = S.flash(flash_nr);
Vm = F.V(:);  Im = F.I(:);
ok = Vm >= 0 & Im >= 0;                       % kun første kvadrant (fjerner også starttransienten)
Vm = Vm(ok);  Im = Im(ok);
Pm = Vm .* Im;
Ns = noegletal(Vm, Im);                       % lokale fit dæmper målestøjen

%% Afvigelse langs kurven
% Modellens strøm ved de målte spændinger (kun inden for modellens område)
[Vu, iu] = unique(M.V);
Iu       = M.I(iu);
I_mod    = interp1(Vu, Iu, Vm, 'linear', NaN);
f        = ~isnan(I_mod);
RMSE_I   = sqrt(mean((Im(f) - I_mod(f)).^2));
nRMSE_I  = RMSE_I / Nm.Isc * 100;

afv = @(model, maal) (maal - model) / model * 100;

%% Figur
cI = [0 0.4470 0.7410];                       % strøm: blå
cP = [0.8500 0.3250 0.0980];                  % effekt: orange

[xl, yI, yP, nt] = akser(max(Nm.Voc, Ns.Voc), max([M.I; Im]), max([M.P; Pm]), ...
                         x_lim, yI_lim, yP_lim);

% Layout i cm: hovedplot øverst, afvigelsespanel nederst, samme bredde
B  = 14;   ml = 1.6;  mr = 1.7;               % figurbredde, venstre/højre margen
mb = 1.2;  mt = 0.3;                          % margen under/over
ha = 2.4;  gap = 0.25;                        % afvigelsespanelets højde og afstand
if ~vis_afv, ha = 0; gap = 0; end
hh = 6.8;                                     % hovedplottets højde
H  = mb + ha + gap + hh + mt;
fig = figure('Units', 'centimeters', 'Position', [2 2 B H], 'Color', 'w');
pos = @(y, h) [ml/B, y/H, (B - ml - mr)/B, h/H];
ax  = axes(fig, 'Position', pos(mb + ha + gap, hh));

% Målemarkører jævnt fordelt langs kurven, som den ser ud på skærmen
nx = @(v) (v - xl(1))/diff(xl);
nI = @(i) (i - yI(1))/diff(yI);
nP = @(p) (p - yP(1))/diff(yP);
if isinf(n_markoerer)
    idxI = 1:numel(Vm);  idxP = idxI;
else
    ar   = (B - ml - mr)/hh;                  % hovedplottets bredde/højde
    idxI = jaevn(nx(Vm), nI(Im), n_markoerer, ar);
    idxP = jaevn(nx(Vm), nP(Pm), n_markoerer, ar);
end
mk = {'LineStyle', 'none', 'MarkerSize', 4, 'LineWidth', 0.8, 'MarkerFaceColor', 'none'};

% --- Venstre akse: strøm (markører først, modellinjen ovenpå gennem dem) ---
yyaxis(ax, 'left')
hIm = plot(ax, Vm, Im, 'o', mk{:}, 'Color', cI, 'MarkerIndices', idxI, 'Tag', 'maaling_I');
hold(ax, 'on')
hI  = plot(ax, M.V, M.I, '-', 'Color', cI, 'LineWidth', 1.3, 'Tag', 'model_I');
ylabel(ax, 'Strøm I [A]')

% --- Højre akse: effekt ---
yyaxis(ax, 'right')
hPm = plot(ax, Vm, Pm, 'o', mk{:}, 'Color', cP, 'MarkerIndices', idxP, 'Tag', 'maaling_P');
hold(ax, 'on')
hP  = plot(ax, M.V, M.P, '-', 'Color', cP, 'LineWidth', 1.3, 'Tag', 'model_P');
% MPP: målingens rude bagved og lidt større, så modellens cirkel ses ovenpå
plot(ax, Ns.Vmpp, Ns.Pmpp, 'kd', 'MarkerFaceColor', [1 0.8 0], 'MarkerSize', 8, 'Tag', 'maaling_MPP')
plot(ax, Nm.Vmpp, Nm.Pmpp, 'ko', 'MarkerFaceColor', 'r', 'MarkerSize', 5, 'Tag', 'model_MPP')
ylabel(ax, 'Effekt P [W]')

saet_akser(ax, xl, yI, yP, nt, cI, cP)
if vis_afv
    set(ax, 'XTickLabel', [])                 % x-tallene står under afvigelsespanelet
else
    xlabel(ax, 'Spænding V [V]')
end

% --- Legend og tabel, placeret hvor de dækker færrest punkter ---
xy = [nx(M.V) nI(M.I);  nx(M.V) nP(M.P);  nx(Vm) nI(Im);  nx(Vm) nP(Pm);
      nx([Nm.Vmpp; Ns.Vmpp]) nP([Nm.Pmpp; Ns.Pmpp])];

lg = legend([hI hP hIm hPm], {'I model', 'P model', ['I ' maalenavn], ['P ' maalenavn]}, ...
    'NumColumns', 2, 'FontSize', 8, 'AutoUpdate', 'off');
R  = placer(lg, ax, xy, zeros(0, 4));

if vis_tabel
    raek  = @(n, a, b, d) sprintf(['%-9s%8.' d 'f%8.' d 'f%+7.1f%%'], n, a, b, afv(a, b));
    tekst = { sprintf('%-9s%8s%8s%8s', '', 'Model', 'Måling', 'Afv.'), ...
              raek('Isc [A]',  Nm.Isc,  Ns.Isc,  '2'), ...
              raek('Voc [V]',  Nm.Voc,  Ns.Voc,  '2'), ...
              raek('Vmp [V]',  Nm.Vmpp, Ns.Vmpp, '2'), ...
              raek('Imp [A]',  Nm.Impp, Ns.Impp, '2'), ...
              raek('Pmax [W]', Nm.Pmpp, Ns.Pmpp, '1'), ...
              raek('FF [-]',   Nm.FF,   Ns.FF,   '3'), ...
              sprintf('RMSE(I) = %.3f A (%.1f%% af Isc)', RMSE_I, nRMSE_I) };
    tb = text(ax, 0, 0, tekst, 'Units', 'normalized', 'VerticalAlignment', 'bottom', ...
        'Interpreter', 'none', 'FontName', 'FixedWidth', 'FontSize', 7.5, ...
        'BackgroundColor', 'w', 'EdgeColor', [0.6 0.6 0.6], 'Margin', 3);
    placer(tb, ax, xy, R);
end
hold(ax, 'off')

% --- Afvigelsespanel: I_måling - I_model for alle målepunkter ---
if vis_afv
    axa = axes(fig, 'Position', pos(mb, ha));
    dI  = Im - I_mod;                         % NaN uden for modellens spændingsområde
    plot(axa, xl, [0 0], '-', 'Color', [0.35 0.35 0.35], 'LineWidth', 0.8, 'HandleVisibility', 'off')
    hold(axa, 'on')
    plot(axa, Vm, dI, '.', 'Color', cI, 'MarkerSize', 5, 'Tag', 'afvigelse_I')
    hold(axa, 'off')

    % Symmetrisk skala ud fra 99 %-fraktilen, så få spidser ved Voc (hvor
    % kurven er stejl) ikke presser resten af afvigelserne flade
    a = sort(abs(dI(f)));
    r = 1.15*a(max(1, ceil(0.99*numel(a))));
    if ~(r > 0), r = 1e-3; end
    s = paent(r/2);   lim = s*ceil(r/s);
    ylim(axa, [-lim lim]);   yticks(axa, -lim:s:lim)
    xlim(axa, xl);           xticks(axa, ax.XTick)
    ylabel(axa, '\DeltaI [A]')
    xlabel(axa, 'Spænding V [V]')
    axa.YAxis.Color = cI;  axa.FontSize = 9;
    grid(axa, 'on');  box(axa, 'on')
    try, linkaxes([ax axa], 'x'); catch, end  % zoom følges ad i .fig-filen
end

%% Udskriv resultater
felter = {'Isc', 'Voc', 'Vmpp', 'Impp', 'Pmpp', 'FF'};
res.model   = Nm;
res.maaling = Ns;
for k = 1:numel(felter)
    res.afv_pct.(felter{k}) = afv(Nm.(felter{k}), Ns.(felter{k}));
end
res.RMSE_I      = RMSE_I;
res.nRMSE_I_pct = nRMSE_I;
res.n_punkter   = nnz(f);
res.spire_hoved = F.hoved;                    % Spires egne nøgletal for flashen

fprintf('\nSpire-fil : %s (flash %d)\n', spirefil, flash_nr);
fprintf('Spire     : G = %.1f %% af 1000 W/m^2', F.G_pct);
if isfield(S.meta, 'ModuleTemp') && isnumeric(S.meta.ModuleTemp)
    fprintf(', T_modul = %.1f °C', S.meta.ModuleTemp);
end
fprintf('\n');
if ~isnan(T_model)
    fprintf('Model     : T = %g °C\n', T_model);
end
fprintf('%-10s%9s%9s%9s\n', '', 'Model', 'Måling', 'Afv.');
enh = {'A', 'V', 'V', 'A', 'W', '-'};
for k = 1:numel(felter)
    fprintf('%-6s[%s]%9.3f%9.3f%+8.1f %%\n', felter{k}, enh{k}, ...
        Nm.(felter{k}), Ns.(felter{k}), res.afv_pct.(felter{k}));
end
fprintf('Spire selv: Pmax = %.2f W\n', F.hoved.Pmax);
fprintf('RMSE(I)   = %.3f A (%.1f %% af Isc) over %d punkter\n', RMSE_I, nRMSE_I, nnz(f));

%% Gem
if ~isempty(gemnavn)
    if ~isfolder(mappe), mkdir(mappe); end
    gemfil = fullfile(mappe, gemnavn);
    exportgraphics(fig, [gemfil '.pdf'], 'ContentType', 'vector');
    savefig(fig, [gemfil '.fig']);
    fprintf('Gemt      : %s.pdf / .fig\n', gemfil);
end


%% ======================= LOKALE FUNKTIONER =======================
function idx = jaevn(xn, yn, n, ar)
%JAEVN  n indeks med lige stor afstand langs kurven, som den ser ud på
%   skærmen (ar = aksernes bredde/højde). Uden dette klumper markørerne sig
%   ved knæet, hvor Spire måler tættest.
s = [0; cumsum(hypot(diff(xn)*ar, diff(yn)))];
if s(end) == 0, idx = 1; return; end
[~, idx] = min(abs(s - linspace(0, s(end), n)), [], 1);
idx = unique(idx);
end

function S = laes_spire(fil)
%LAES_SPIRE  Indlæser en CSV-eksport fra Spire-solsimulatoren.
%   S = laes_spire(fil) returnerer
%     S.meta    struct med alle hovedfelter (Voc, Isc, ModuleTemp, Irradiance, ...).
%               Feltnavnene er nøglerne uden mellemrum og kolon. Optræder en
%               nøgle flere gange (fx "Corrected To"), får de næste _1, _2, ...
%     S.flash   struct-array med én post pr. flash (MCMode giver op til tre):
%       .V, .I        IV-kurven [V], [A] (rå data, sorteret efter V)
%       .refcelle     referencecellens signal pr. punkt [% af 1000 W/m^2]
%       .lampeI       lampestrøm pr. punkt [% af nominel]
%       .G_pct        indstrålingen i hovedet (Irradiance, Irradiance2, ...) [%]
%       .hoved        simulatorens nøgletal for flashen: Voc, Isc, Pmax, Vpm, Ipm, FF
%     S.blokke  alle datablokke med navn og kolonnenavne, som de står i filen
%
%   Filen har først "Nøgle: ,værdi"-linjer og derefter datablokke, der hver
%   starter med en linje som " Voltage:    , Current:". Blokkene for flash k
%   hedder "Voltage<k>" og "Ref Cell<k>" (ingen endelse for den første).

linjer = splitlines(fileread(fil));

meta   = struct();
blokke = struct('navn', {}, 'kolonner', {}, 'data', {});
aktiv  = 0;                                    % blok, der fyldes lige nu (0 = ingen)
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

% Saml flashene: "Voltage", "Voltage2", ... og de tilhørende "Ref Cell"-blokke
navne = {blokke.navn};
iv    = find(startsWith(navne, 'Voltage'));
flash = struct('V', {}, 'I', {}, 'refcelle', {}, 'lampeI', {}, 'G_pct', {}, 'hoved', {});
for j = iv
    s  = erase(navne{j}, 'Voltage');                          % '', '2', '3'
    D  = blokke(j).data;
    rc = find(strcmp(navne, ['Ref Cell' s]), 1);
    R  = nan(size(D));
    if ~isempty(rc) && size(blokke(rc).data, 1) == size(D, 1)
        R = blokke(rc).data;                                  % samme punkter som IV-blokken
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
%AKSER  Automatiske aksegrænser. Begge y-akser får samme antal intervaller n
%   med pæne trin (1, 2, 2,5 eller 5 x 10^k), så gitterlinjerne flugter med
%   tallene på begge akser. Faste grænser ([] = automatisk) overtrumfer.
luft = 1.12;                                     % plads over kurverne
if isempty(x_lim)
    s  = paent(Vmax*1.02/8);
    xl = [0 s*ceil(Vmax*1.02/s)];
else
    xl = x_lim;
end
bedst = inf;
for k = 4:7                                      % vælg n med mindst tom plads
    sI = paent(Imax*luft/k);  sP = paent(Pmax*luft/k);
    spild = sI*k/(Imax*luft) + sP*k/(Pmax*luft);
    if spild < bedst - 1e-9
        bedst = spild;  n = k;  yI = [0 sI*k];  yP = [0 sP*k];
    end
end
if ~isempty(yI_lim), yI = yI_lim; end
if ~isempty(yP_lim), yP = yP_lim; end
if ~isempty(yI_lim) || ~isempty(yP_lim)          % faste grænser: find fælles n, hvis muligt
    n = NaN;
    for k = 4:8
        if er_paen(diff(yI)/k) && er_paen(diff(yP)/k), n = k; break; end
    end
end
end

function s = paent(x)
% Mindste pæne trin >= x.
e = 10^floor(log10(x));
k = [1 2 2.5 5 10];
s = k(find(k*e >= x*(1 - 1e-9), 1))*e;
end

function ok = er_paen(x)
ok = abs(paent(x) - x) < 1e-9*x;
end

function saet_akser(ax, xl, yI, yP, n, cI, cP)
% Grænser, flugtende gitter, aksefarver som kurverne og ens skrift.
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
%PLACER  Flytter en legend eller tekstboks derhen i akserne, hvor den dækker
%   færrest datapunkter og ikke overlapper allerede placerede objekter.
%   xy       Nx2 datapunkter i aksenormaliserede koordinater (0-1)
%   optaget  Kx4 rektangler [x y b h], der ikke må dækkes
%   rekt     det valgte rektangel, så næste objekt kan undgå det
drawnow
pad  = 0.015;
erLg = isa(h, 'matlab.graphics.illustration.Legend');
ap   = ax.Position;                             % aksernes placering i figuren (normaliseret)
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
if isempty(xs) || isempty(ys)                   % for stor til akserne: lad den være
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
        c = c + 0.5*min([x, 1 - x - b, y, 1 - y - hh]);   % foretræk tæt på kanten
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
%NOEGLETAL  Isc, Voc, Vmpp, Impp, Pmpp og FF for en IV-kurve (samme metode
%   som iv_noegletal.m). Lokale fit dæmper støj i målinger:
%     Isc: ret linje gennem V < 10 % af Voc
%     Voc: ret linje V(I) gennem |I| < 10 % af Isc, ekstrapoleret til I = 0
%     MPP: 3.-gradspolynomium P(V) inden for +-4 % af Voc om det højeste punkt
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