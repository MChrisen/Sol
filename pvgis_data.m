%% PVGIS_DATA  PVGIS-TMY til lookup-tabellerne, med tidsvektor i UTC-sekunder.
% Henter TMY'en, finder og udfylder huller i stråling, temperatur og vind og
% gemmer resultatet i pvgis_data.mat. Hullerne findes automatisk, så listen
% passer, også hvis PVGIS opdaterer TMY'en. Kræver solar_position1.m på stien.

%% 1. Hent TMY fra PVGIS som JSON
url  = 'https://re.jrc.ec.europa.eu/api/v5_3/tmy?lat=57.05&lon=9.92&outputformat=json';
data = webread(url, weboptions('Timeout', 60));
tmy  = struct2table(data.outputs.tmy_hourly);
disp(tmy.Properties.VariableNames)
Gh   = tmy.G_h_;                         % G(h):  global vandret        [W/m^2]
Gbn  = tmy.Gb_n_;                        % Gb(n): direkte normal        [W/m^2]
Gdh  = tmy.Gd_h_;                        % Gd(h): diffus vandret        [W/m^2]
Ta   = tmy.T2m;                          % T2m:   lufttemperatur i 2 m  [degC]
v10  = tmy.WS10m;                        % WS10m: vindhastighed i 10 m  [m/s]
% Tidsforskydningen står i JSON under inputs.location. I CSV-filen står den
% i headeren som 'Irradiance Time Offset (h): x.xxx'.
off  = data.inputs.location.irradiance_time_offset;     % [h]

% Hvilke måneder TMY'en er sat sammen af (skifter, hvis PVGIS opdaterer den)
if isfield(data.outputs, 'months_selected')
    ms = struct2table(data.outputs.months_selected);
    fprintf('Måneder i TMY''en: %s\n', strjoin(compose('%d/%d', ms.month, ms.year), ', '));
end

%% 2. Tidsvektor: hvornår hver måling gælder, i sekunder fra 1. januar kl. 00 UTC
% Række k har tidsstemplet (k-1) timer, men værdien hører til (k-1) timer + off.
assert(all(cellfun(@numel, {Gh, Gbn, Gdh, Ta, v10}) == 8760), ...
    'Forventer 8760 timeværdier');
Gh = Gh(:);  Gbn = Gbn(:);  Gdh = Gdh(:);  Ta = Ta(:);  v10 = v10(:);
k   = (1:8760).';
t_k = (k - 1)*3600 + off*3600;          % [s]
dag = floor((k - 1)/24) + 1;            % dag i året, 1-365
alpha = solar_position1(t_k);           % solhøjde på måletidspunktet [grader]

%% 3. Huller i strålingen (Claude)
% a) Ugyldige værdier: NaN eller negative
ugyldig = isnan(Gh) | isnan(Gbn) | isnan(Gdh) | Gh < 0 | Gbn < 0 | Gdh < 0;

% b) Hele døgn uden stråling
Hmax  = accumarray(dag, Gh, [365 1], @max);
dage  = find(Hmax == 0).';

% c) Enkelte timer med G_h = 0, selvom solen står over 5 grader. Diffus
%    stråling er altid større end 0 om dagen, så det er manglende data.
timer = find((alpha > 5 & Gh == 0 & Hmax(dag) > 0) | ugyldig).';

% Først enkelte timer: lineær interpolation mellem timen før og efter
Gh(timer) = NaN;  Gbn(timer) = NaN;  Gdh(timer) = NaN;
Gh  = fillmissing(Gh,  'linear');
Gbn = fillmissing(Gbn, 'linear');
Gdh = fillmissing(Gdh, 'linear');

% Derefter hele døgn (så nabodøgnene allerede er rettet): timevis middel af nærmeste gyldige døgn før og efter
for d = dage
    i  = (d - 1)*24 + (1:24);
    nb = naboer(d, dage);                     % 1 eller 2 gyldige nabodøgn
    j  = (nb(:) - 1)*24 + (1:24);             % numel(nb) x 24
    Gh(i)  = mean(Gh(j), 1);
    Gbn(i) = mean(Gbn(j), 1);
    Gdh(i) = mean(Gdh(j), 1);
end

%% 4. Huller i temperatur og vind
% Ugyldige værdier, enkeltstående spidser og værdier, der står fast i mange
% timer (typisk tegn på udfyldte data). Grænserne er bevidst brede.
[Ta,  hT] = ret_serie(Ta,  [-40 45], 8,  12);   % [degC]: interval, spids, fast i timer
[v10, hV] = ret_serie(v10, [0 40],   10, 12);   % [m/s]

%% 5. Rapport
md   = [31 28 31 30 31 30 31 31 30 31 30 31];
dato = @(d) sprintf('%d/%d', d - sum(md(1:find(cumsum(md) >= d, 1) - 1)), find(cumsum(md) >= d, 1));
liste = @(r) strjoin(arrayfun(@(x) sprintf('%s kl. %02d', dato(dag(x)), mod(x - 1, 24)), ...
                     r, 'UniformOutput', false), ', ');
fprintf('\nUdfyldt i strålingen: %d døgn og %d timer\n', numel(dage), numel(timer));
if ~isempty(dage),  fprintf('  Døgn:  %s\n', strjoin(arrayfun(dato, dage, 'UniformOutput', false), ', ')); end
if ~isempty(timer), fprintf('  Timer (UTC): %s\n', liste(timer)); end
fprintf('Udfyldt i temperaturen: %d timer%s\n', numel(hT), tekst(hT, liste));
fprintf('Udfyldt i vinden:       %d timer%s\n', numel(hV), tekst(hV, liste));

%% 6. Gem
assert(~any(isnan([Gh; Gbn; Gdh; Ta; v10])), 'Der er stadig NaN efter udfyldningen');
save('pvgis_data.mat', 't_k', 'Gh', 'Gbn', 'Gdh', 'Ta', 'v10', 'off');
fprintf('\nGemt pvgis_data.mat: offset = %.3f h (%.0f min efter hel time)\n', off, off*60);
fprintf('Ta: %.1f til %.1f degC, v10: middel %.1f m/s\n', min(Ta), max(Ta), mean(v10));


%% ===================== Lokale funktioner =====================

function nb = naboer(d, huldage)
% Nærmeste døgn før og efter d, der ikke selv er et huldøgn.
nb = [];
f = d - 1;  while f >= 1   && ismember(f, huldage), f = f - 1; end
e = d + 1;  while e <= 365 && ismember(e, huldage), e = e + 1; end
if f >= 1,   nb(end + 1) = f; end
if e <= 365, nb(end + 1) = e; end
end

function [x, hul] = ret_serie(x, interval, spids, n_fast)
% Markerer og udfylder huller i en timeserie:
%   - NaN eller uden for interval
%   - enkeltstående spidser: springer mere end 'spids' op (ned) fra timen
%     før og tilbage igen til timen efter
%   - samme værdi n_fast timer i træk eller mere (hele forløbet markeres)
N = numel(x);
m = isnan(x) | x < interval(1) | x > interval(2);
d1 = [0; diff(x)];   d2 = [diff(x); 0];
m = m | (abs(d1) > spids & abs(d2) > spids & sign(d1) ~= sign(d2));
start = 1;
for i = 2:N + 1
    if i > N || x(i) ~= x(start)
        if i - start >= n_fast, m(start:i - 1) = true; end
        start = i;
    end
end
hul = find(m).';
x(m) = NaN;
x = fillmissing(x, 'linear', 'EndValues', 'nearest');
% Advarsel ved lange huller, hvor lineær interpolation er en grov antagelse
L = diff([0; m; 0]);
laengde = find(L == -1) - find(L == 1);
if any(laengde > 6)
    warning('Hul på op til %d timer udfyldt lineært - tjek det.', max(laengde));
end
end

function s = tekst(h, liste)
if isempty(h), s = ''; else, s = [': ' liste(h(1:min(10, end)))]; end
if numel(h) > 10, s = [s ', ...']; end
end