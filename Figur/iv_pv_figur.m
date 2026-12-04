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

%% ===================== INDSTILLINGER – RET HER =====================
beskrivelse  = 'MLT_3delstrenge';  % hvad der er simuleret, fx 'MLT_3delstrenge' eller 'T2-C5-f50'
G_sim        = G_cell;             % indstrålingen modellen brugte [W/m^2] – 60x1 eller 1 værdi
                                   % pr. delstreng, fx [G1 G2 G3]
T_sim        = T_cell;             % celletemperaturen modellen brugte [°C eller K] – eller et tal,
                                   % hvis den står fast i modellen
n_delstrenge = 3;
mappe        = 'LabModelFigur';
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

% Hent signaler fra simuleringen
V = out.Voltage.Data(:);
I = out.Current.Data(:);
P = out.Power.Data(:);

% Behold kun første kvadrant (fjerner halen, hvor I < 0 efter V_oc)
m = I >= 0;
V = V(m);  I = I(m);  P = P(m);

% Find maksimum power point
[Pmax, k] = max(P);
Vmp = V(k);
Imp = I(k);

guide = {':', 'Color', [0.45 0.45 0.45], 'LineWidth', 1, 'HandleVisibility', 'off'};

figure
set(gcf, 'Units', 'centimeters', 'Position', [2 2 14 9])

% --- Venstre akse: strøm ---
yyaxis left
hI = plot(V, I, 'LineWidth', 1.5, 'Tag', 'model_I'); hold on
plot([0 Vmp], [Imp Imp], guide{:})                         % Imp ud til venstre akse
plot(Vmp, Imp, 'ko', 'MarkerFaceColor', 'k', 'MarkerSize', 6, ...
    'HandleVisibility', 'off')
ylabel('Strøm I [A]')
ylim([0 10])

% --- Højre akse: effekt ---
yyaxis right
hP = plot(V, P, 'LineWidth', 1.5, 'Tag', 'model_P'); hold on
plot([Vmp Vmp], [0 Pmax], guide{:})                        % Vmp ned til x-aksen
plot([Vmp 40],  [Pmax Pmax], guide{:})                     % Pmax ud til højre akse
hM = plot(Vmp, Pmax, 'ko', 'MarkerFaceColor', 'r', 'MarkerSize', 7, 'Tag', 'model_MPP');
ylabel('Effekt P [W]')
ylim([0 260])

xlabel('Spænding V [V]')
xlim([0 40])
grid on

% Tekstboks med MPP-værdier (normaliserede aksekoordinater)
text(0.04, 0.74, sprintf('V_{mp} = %.2f V\nI_{mp} = %.2f A\nP_{max} = %.1f W', ...
    Vmp, Imp, Pmax), 'Units', 'normalized', 'VerticalAlignment', 'top', ...
    'BackgroundColor', 'w', 'EdgeColor', [0.6 0.6 0.6], 'Margin', 4, 'FontSize', 9)

% Legend kun med de ønskede objekter – ingen 'data1'
legend([hI hP hM], {'I', 'P', 'MPP'}, 'Location', 'south', ...
    'Orientation', 'horizontal', 'AutoUpdate', 'off')
hold off

fprintf('%s\nMPP: Vmp = %.2f V, Imp = %.2f A, Pmax = %.2f W\n', navn, Vmp, Imp, Pmax);

% --- Gem ---
exportgraphics(gcf, [fil '.pdf'], 'ContentType', 'vector');   % til rapporten
savefig(gcf, [fil '.fig']);                                    % til senere redigering
% Alt samles i én struct, så .mat-filen kun indeholder én variabel: resultat
resultat = struct( ...
    'navn',        navn, ...
    'beskrivelse', beskrivelse, ...
    'tidspunkt',   datetime('now'), ...
    'G',           G_sim, ...          % indstråling [W/m^2], som modellen fik den
    'T',           T_sim, ...          % celletemperatur [°C]
    'V', V, 'I', I, 'P', P, ...        % IV- og PV-kurve (første kvadrant)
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