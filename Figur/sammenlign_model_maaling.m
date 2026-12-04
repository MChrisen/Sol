%% Sammenligning af model og Spire-måling – IV- og PV-kurve oven i hinanden
% Indlæser modeldata (.mat fra iv_pv_model_figur.m) og en CSV-eksport fra
% Spire-solsimulatoren, tegner dem i samme layout som modelfiguren og
% gemmer som .pdf og .fig. laes_spire ligger som lokal funktion nederst,
% så scriptet er selvstændigt.

%% ===================== INDSTILLINGER – RET HER =====================
modelnavn = 'MLT_3delstrenge_G250-750-500_T25_model';    % uden endelse, som iv_pv_model_figur.m navngav den
spirefil  = fullfile('LabData', 'MLT_3delstrenge_G250-750-500_maaling.csv');
flash_nr  = 1;              % hvilken flash i filen (MCMode giver op til 3)
maalenavn = 'Spire';        % betegnelse for målingen i legenden

mappe     = 'LabModelFigur';                              % model-.mat ligger her, figur gemmes her
gemnavn   = [erase(modelnavn, '_model') '_sammenligning']; % '' = gem ikke

% Plot
x_lim     = [0 40];         % [V]
yI_lim    = [0 10];         % [A]
yP_lim    = [0 260];        % [W]
hver      = 5;              % vis kun hver n'te målepunkt som markør (kun plot)
tekst_pos = [0.04 0.74];    % tekstboksens øverste venstre hjørne (normaliseret)
% ====================================================================

%% Indlæs model
modelmat = fullfile(mappe, [modelnavn '.mat']);
M = load(modelmat, 'V', 'I', 'P', 'Vmp', 'Imp', 'Pmax');
T_model = NaN;                                % findes kun i .mat-filer fra den nye version
vars = whos('-file', modelmat);
if any(strcmp({vars.name}, 'T_sim'))
    tmp = load(modelmat, 'T_sim');  T_model = tmp.T_sim;
end

%% Indlæs måling
S = laes_spire(spirefil);
if flash_nr > numel(S.flash)
    error('Filen indeholder kun %d flash(es), men flash_nr = %d.', numel(S.flash), flash_nr);
end
F  = S.flash(flash_nr);
Vm = F.V(:);  Im = F.I(:);
ok = Vm >= 0 & Im >= 0;                       % kun første kvadrant
Vm = Vm(ok);  Im = Im(ok);
Pm = Vm .* Im;

[Pmax_m, k] = max(Pm);
Vmp_m = Vm(k);
Imp_m = Im(k);

%% Nøgletal
% Modellens strøm ved de målte spændinger (kun inden for modellens område)
[Vu, iu] = unique(M.V);
Iu       = M.I(iu);
I_mod    = interp1(Vu, Iu, Vm, 'linear', NaN);
f        = ~isnan(I_mod);
RMSE_I   = sqrt(mean((Im(f) - I_mod(f)).^2));
Isc_mod  = interp1(Vu, Iu, 0, 'linear', 'extrap');
nRMSE_I  = RMSE_I / Isc_mod * 100;

afv = @(model, maal) (maal - model) / model * 100;

%% Figur
cI    = [0 0.4470 0.7410];                    % standardfarver for venstre/højre akse
cP    = [0.8500 0.3250 0.0980];
guide = {':', 'Color', [0.45 0.45 0.45], 'LineWidth', 1, 'HandleVisibility', 'off'};
idx   = 1:max(1, round(hver)):numel(Vm);      % markører, der vises

figure
set(gcf, 'Units', 'centimeters', 'Position', [2 2 14 9])

% --- Venstre akse: strøm ---
yyaxis left
hI  = plot(M.V, M.I, '-', 'Color', cI, 'LineWidth', 1.5, 'Tag', 'model_I'); hold on
hIm = plot(Vm, Im, 'o', 'Color', cI, 'LineStyle', 'none', 'MarkerSize', 3.5, ...
    'MarkerIndices', idx, 'Tag', 'maaling_I');
plot([0 M.Vmp], [M.Imp M.Imp], guide{:})
plot(M.Vmp, M.Imp, 'ko', 'MarkerFaceColor', 'k', 'MarkerSize', 6, 'HandleVisibility', 'off')
ylabel('Strøm I [A]')
ylim(yI_lim)

% --- Højre akse: effekt ---
yyaxis right
hP  = plot(M.V, M.P, '-', 'Color', cP, 'LineWidth', 1.5, 'Tag', 'model_P'); hold on
hPm = plot(Vm, Pm, 's', 'Color', cP, 'LineStyle', 'none', 'MarkerSize', 3.5, ...
    'MarkerIndices', idx, 'Tag', 'maaling_P');
plot([M.Vmp M.Vmp], [0 M.Pmax], guide{:})
plot([M.Vmp x_lim(2)], [M.Pmax M.Pmax], guide{:})
hM  = plot(M.Vmp, M.Pmax, 'ko', 'MarkerFaceColor', 'r', 'MarkerSize', 7, 'Tag', 'model_MPP');
hMm = plot(Vmp_m, Pmax_m, 'kd', 'MarkerFaceColor', [1 0.8 0], 'MarkerSize', 7, 'Tag', 'maaling_MPP');
ylabel('Effekt P [W]')
ylim(yP_lim)

xlabel('Spænding V [V]')
xlim(x_lim)
grid on

% Tekstboks: model vs. måling (fast bredde, så kolonnerne flugter)
raek  = @(n, a, b) sprintf('%-9s%7.2f%8.2f%+8.1f%%', n, a, b, afv(a, b));
tekst = { sprintf('%-9s%7s%8s%9s', '', 'Model', 'Måling', 'Afv.'), ...
          raek('Vmp [V]',  M.Vmp,  Vmp_m), ...
          raek('Imp [A]',  M.Imp,  Imp_m), ...
          raek('Pmax [W]', M.Pmax, Pmax_m), ...
          sprintf('RMSE(I) = %.3f A (%.1f%% af Isc)', RMSE_I, nRMSE_I) };
text(tekst_pos(1), tekst_pos(2), tekst, 'Units', 'normalized', ...
    'VerticalAlignment', 'top', 'Interpreter', 'none', 'FontName', 'FixedWidth', ...
    'BackgroundColor', 'w', 'EdgeColor', [0.6 0.6 0.6], 'Margin', 4, 'FontSize', 8)

legend([hI hP hM hIm hPm hMm], ...
    {'I model', 'P model', 'MPP model', ['I ' maalenavn], ['P ' maalenavn], ['MPP ' maalenavn]}, ...
    'Location', 'south', 'NumColumns', 3, 'FontSize', 8, 'AutoUpdate', 'off')
hold off

%% Udskriv resultater
res.model   = struct('Vmp', M.Vmp, 'Imp', M.Imp, 'Pmax', M.Pmax);
res.maaling = struct('Vmp', Vmp_m, 'Imp', Imp_m, 'Pmax', Pmax_m);
res.afv_pct = struct('Vmp', afv(M.Vmp, Vmp_m), 'Imp', afv(M.Imp, Imp_m), ...
                     'Pmax', afv(M.Pmax, Pmax_m));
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
fprintf('Model     : Vmp = %.2f V, Imp = %.2f A, Pmax = %.2f W\n', M.Vmp, M.Imp, M.Pmax);
fprintf('Måling    : Vmp = %.2f V, Imp = %.2f A, Pmax = %.2f W\n', Vmp_m, Imp_m, Pmax_m);
fprintf('Spire selv: Pmax = %.2f W\n', F.hoved.Pmax);
fprintf('Afvigelse : Vmp %+.1f %%, Imp %+.1f %%, Pmax %+.1f %%\n', ...
    res.afv_pct.Vmp, res.afv_pct.Imp, res.afv_pct.Pmax);
fprintf('RMSE(I)   = %.3f A (%.1f %% af Isc) over %d punkter\n', RMSE_I, nRMSE_I, nnz(f));

%% Gem
if ~isempty(gemnavn)
    if ~isfolder(mappe), mkdir(mappe); end
    gemfil = fullfile(mappe, gemnavn);
    exportgraphics(gcf, [gemfil '.pdf'], 'ContentType', 'vector');
    savefig(gcf, [gemfil '.fig']);
    fprintf('Gemt      : %s.pdf / .fig\n', gemfil);
end


%% ======================= LOKALE FUNKTIONER =======================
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