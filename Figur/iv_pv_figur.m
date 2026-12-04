%% IV-PV-figur fra simuleringen – gemmer PDF (rapport), FIG (redigering) og MAT (data)
% Kør efter simuleringen, så 'out' ligger i workspace.
%
% Filnavnet dannes automatisk ud fra indstråling og temperatur:
%   <beskrivelse>_G<indstråling>_T<temperatur>_model
% Indstrålingsdelen afhænger af, hvordan G varierer:
%   Alle celler ens                    -> G1000
%   Ens inden for hver delstreng       -> G250-750-500     (delstreng 1-2-3)
%   Varierer inden for en delstreng    -> G1000-500til1000-1000
%                                         (min til max i den delstreng)
% I det sidste tilfælde siger navnet kun, HVOR der er variation – skriv
% derfor skyggemønstret i 'beskrivelse' (fx 'C5-f50'). Den fulde
% G-vektor gemmes altid i .mat-filen.
%
% Figuren: modellen er blå (sammenligningsscriptet tegner målinger orange),
% kurverne er mærket I og P direkte, akserne skaleres automatisk med
% flugtende gitter, og tekstboksen placeres, hvor den dækker mindst.

%% ===================== INDSTILLINGER – RET HER =====================
beskrivelse  = 'MLT_3delstrenge';  % hvad der er simuleret, fx 'MLT_3delstrenge' eller 'T2-C5-f50'
G_sim        = G_cell;             % indstrålingen modellen brugte [W/m^2] – 60x1 eller 1 værdi
                                   % pr. delstreng, fx [G1 G2 G3]
T_sim        = T_cell;             % celletemperaturen modellen brugte [°C eller K] – eller et tal,
                                   % hvis den står fast i modellen
n_delstrenge = 3;
mappe        = 'LabModelFigur';

% Akser: [] = automatisk. Sæt faste grænser, hvis flere figurer skal have
% samme skala side om side, fx x_lim = [0 40]; yI_lim = [0 10]; yP_lim = [0 250];
x_lim  = [];
yI_lim = [];
yP_lim = [];
% ====================================================================

% Modellen regner i kelvin – navn og .mat-fil bruger °C
if T_sim > 150
    T_sim = T_sim - 273.15;
end

navn = [lav_navn(beskrivelse, G_sim, T_sim, n_delstrenge) '_model'];
if ~isfolder(mappe), mkdir(mappe); end
fil = fullfile(mappe, navn);
if isfile([fil '.mat'])
    warning('%s findes allerede og bliver overskrevet.', navn);
end

%% Hent signaler og nøgletal
V = out.Voltage.Data(:);
I = out.Current.Data(:);
P = out.Power.Data(:);
[V, o] = sort(V);  I = I(o);  P = P(o);

N = noegletal(V(V >= 0), I(V >= 0));          % før halen fjernes, så Voc ligger præcist

% Behold kun første kvadrant (fjerner halen, hvor I < 0 efter V_oc)
m = V >= 0 & I >= 0;
V = V(m);  I = I(m);  P = P(m);

Vmp = N.Vmpp;  Imp = N.Impp;  Pmax = N.Pmpp;

%% Figur
cM    = [0 0.4470 0.7410];                    % model: blå
guide = {':', 'Color', [0.5 0.5 0.5], 'LineWidth', 0.8, 'HandleVisibility', 'off'};
[xl, yI, yP, nt] = akser(N.Voc, max(I), max(P), x_lim, yI_lim, yP_lim);

fig = figure('Units', 'centimeters', 'Position', [2 2 14 9], 'Color', 'w');
ax  = axes(fig);

% --- Venstre akse: strøm ---
yyaxis(ax, 'left')
plot(ax, V, I, '-', 'Color', cM, 'LineWidth', 1.5, 'Tag', 'model_I');  hold(ax, 'on')
plot(ax, [xl(1) Vmp], [Imp Imp], guide{:})                 % Imp ud til venstre akse
plot(ax, Vmp, Imp, 'o', 'MarkerFaceColor', cM, 'MarkerEdgeColor', 'k', ...
    'MarkerSize', 6, 'Tag', 'model_MPP_I')
ylabel(ax, 'Strøm I [A]')

% --- Højre akse: effekt ---
yyaxis(ax, 'right')
plot(ax, V, P, '-', 'Color', cM, 'LineWidth', 1.5, 'Tag', 'model_P');  hold(ax, 'on')
plot(ax, [Vmp Vmp], [yP(1) Pmax], guide{:})                % Vmp ned til x-aksen
plot(ax, [Vmp xl(2)], [Pmax Pmax], guide{:})               % Pmax ud til højre akse
plot(ax, Vmp, Pmax, 'o', 'MarkerFaceColor', cM, 'MarkerEdgeColor', 'k', ...
    'MarkerSize', 7, 'Tag', 'model_MPP')
ylabel(ax, 'Effekt P [W]')

xlabel(ax, 'Spænding V [V]')
saet_akser(ax, xl, yI, yP, nt)

% --- Kurveetiketter og tekstboks ---
[Vu, iu] = unique(V);
VI = 0.45*N.Voc;   VP = 0.5*Vmp;
R  = etiketter(ax, VI, interp1(Vu, I(iu), VI), VP, interp1(Vu, P(iu), VP), xl, yI, yP);

tb = text(ax, 0, 0, sprintf('V_{mp} = %.2f V\nI_{mp} = %.2f A\nP_{max} = %.1f W', ...
    Vmp, Imp, Pmax), 'Units', 'normalized', 'VerticalAlignment', 'bottom', ...
    'BackgroundColor', 'w', 'EdgeColor', [0.6 0.6 0.6], 'Margin', 4, 'FontSize', 9);

% Punkter, tekstboksen skal undgå (aksenormaliseret)
nx = @(v) (v - xl(1))/diff(xl);
nI = @(i) (i - yI(1))/diff(yI);
nP = @(p) (p - yP(1))/diff(yP);
g  = linspace(0, 1, 40)';
xy = [nx(V) nI(I);  nx(V) nP(P);
      nx(xl(1) + g*(Vmp - xl(1)))  nI(Imp)*ones(40, 1);
      nx(Vmp)*ones(40, 1)          nP(yP(1) + g*(Pmax - yP(1)));
      nx(Vmp + g*(xl(2) - Vmp))    nP(Pmax)*ones(40, 1)];
placer(tb, ax, xy, R);
hold(ax, 'off')

fprintf('%s\nIsc = %.2f A, Voc = %.2f V, FF = %.3f\nMPP: Vmp = %.2f V, Imp = %.2f A, Pmax = %.2f W\n', ...
    navn, N.Isc, N.Voc, N.FF, Vmp, Imp, Pmax);

%% Gem
exportgraphics(fig, [fil '.pdf'], 'ContentType', 'vector');   % til rapporten
savefig(fig, [fil '.fig']);                                    % til senere redigering
% Alt samles i én struct, så .mat-filen kun indeholder én variabel: resultat
resultat = struct( ...
    'navn',        navn, ...
    'beskrivelse', beskrivelse, ...
    'tidspunkt',   datetime('now'), ...
    'G',           G_sim, ...          % indstråling [W/m^2], som modellen fik den
    'T',           T_sim, ...          % celletemperatur [°C]
    'V', V, 'I', I, 'P', P, ...        % IV- og PV-kurve (første kvadrant)
    'Isc', N.Isc, 'Voc', N.Voc, 'FF', N.FF, ...
    'Vmp', Vmp, 'Imp', Imp, 'Pmax', Pmax);
save([fil '.mat'], 'resultat');                                % til sammenligning med målinger


%% ======================= LOKALE FUNKTIONER =======================
function navn = lav_navn(beskrivelse, G, T, nd)
%LAV_NAVN  <beskrivelse>_G<...>_T<...> ud fra indstrålingsvektor og temperatur.
G = round(G(:));
if all(G == G(1))                                   % alle celler ens
    gdel = sprintf('G%d', G(1));
elseif mod(numel(G), nd) == 0                       % én kolonne pr. delstreng
    B    = reshape(G, [], nd);
    dele = cell(1, nd);
    for j = 1:nd
        lo = min(B(:, j));  hi = max(B(:, j));
        if lo == hi
            dele{j} = sprintf('%d', lo);
        else
            dele{j} = sprintf('%dtil%d', lo, hi);
        end
    end
    gdel = ['G' strjoin(dele, '-')];
else                                                % passer ikke med delstrengene
    gdel = sprintf('G%dtil%d', min(G), max(G));
end
tdel = ['T' strrep(sprintf('%g', round(T, 1)), '.', 'p')];   % 22.43 -> T22p4, 25 -> T25
navn = strjoin({beskrivelse, gdel, tdel}, '_');
end

function [xl, yI, yP, n] = akser(Vmax, Imax, Pmax, x_lim, yI_lim, yP_lim)
%AKSER  Automatiske aksegrænser. Begge y-akser får samme antal intervaller n
%   med pæne trin (1, 2, 2,5 eller 5 x 10^k), så gitterlinjerne flugter med
%   tallene på begge akser. Faste grænser ([] = automatisk) overtrumfer.
luft = 1.12;                                     % plads over kurverne til etiketter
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

function saet_akser(ax, xl, yI, yP, n)
% Grænser, flugtende gitter, sorte akser og ens skrift.
yyaxis(ax, 'left');   ylim(ax, yI);
if ~isnan(n), yticks(ax, linspace(yI(1), yI(2), n + 1)); end
yyaxis(ax, 'right');  ylim(ax, yP);
if ~isnan(n), yticks(ax, linspace(yP(1), yP(2), n + 1)); end
xlim(ax, xl);
ax.YAxis(1).Color = 'k';  ax.YAxis(2).Color = 'k';
ax.FontSize = 9;
grid(ax, 'on');  box(ax, 'on');
end

function R = etiketter(ax, VI, I_top, VP, P_bund, xl, yI, yP)
%ETIKETTER  Skriver 'I' over strømkurven og 'P' under effektkurven direkte
%   i plottet, så legenden ikke skal forklare, hvilken kurve der er hvilken.
%   R: etiketternes rektangler [x y b h] i aksenormaliserede koordinater.
stil = {'FontSize', 10, 'FontAngle', 'italic', 'FontWeight', 'bold'};
yyaxis(ax, 'left')
tI = text(ax, VI, I_top + 0.03*diff(yI), 'I', stil{:}, ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom');
yyaxis(ax, 'right')
tP = text(ax, VP + 0.015*diff(xl), P_bund - 0.03*diff(yP), 'P', stil{:}, ...
    'HorizontalAlignment', 'left', 'VerticalAlignment', 'top');
drawnow
tI.Units = 'normalized';  tP.Units = 'normalized';
R = [tI.Extent; tP.Extent];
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