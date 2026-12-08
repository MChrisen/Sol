%% LCOE_RAEKKEAFSTAND  Økonomisk optimal rækkeafstand uden elpris.
% For ét typisk modul i et stort anlæg (uendelige rækker):
%   LCOE(d) = [CRF*(C_modul + c_jord*A(d)) + DV + leje*A(d)] / E(d)   [kr/kWh]
%   A(d) = d*W er jorden, modulet "ejer". E(d) er fra sweep-resultaterne.
% CRF fordeler investeringen ud på lige store årlige ydelser over levetiden.
% Degradering og elpris er ikke med endnu.

%% Parametre - PLADSHOLDERE
pris_Wp = 4.0;     % [kr/Wp]      systempris: modul, stativ, kabler, inverterandel, installation
DV_Wp   = 0.05;    % [kr/Wp/år]   drift og vedligehold
c_jord  = 20;      % [kr/m^2]     jordkøb (engangsinvestering). Sæt 0, hvis jorden lejes
leje    = 0;       % [kr/m^2/år]  forpagtning, hvis jorden lejes i stedet
r       = 0.05;    % [-]          kalkulationsrente
n       = 30;      % [år]         levetid
P_stc   = 245;     % [Wp]         REC245PE
orientering = 'landskab';  beta_p = 35;
forhold = [0.001 0.003 0.01 0.03];   % c_jord/C_modul [1/m^2] til figur 1

%% Afledte størrelser
C_modul = pris_Wp*P_stc;                       % [kr/modul]
DV      = DV_Wp*P_stc;                         % [kr/modul/år]
CRF     = r*(1 + r)^n/((1 + r)^n - 1);         % [1/år]

%% Energi pr. modul fra sweepet
rod   = fileparts(fileparts(mfilename('fullpath')));
filer = dir(fullfile(rod, 'Resultater', sprintf('sweep_%s_beta%g_d*.mat', orientering, beta_p)));
if isempty(filer), error('Ingen sweep-resultater for %s, beta = %g.', orientering, beta_p); end
d = zeros(numel(filer), 1);  E = d;
for i = 1:numel(filer)
    s = load(fullfile(filer(i).folder, filer(i).name), 'd', 'E_kWh', 'W');
    d(i) = s.d;  E(i) = s.E_kWh;  W = s.W;
end
[d, i] = sort(d);  E = E(i);
df = linspace(d(1), d(end), 400).';            % fint gitter mellem de kørte d
Ef = interp1(d, E, df, 'pchip');               % [kWh/år]

lcoe = @(cj) (CRF*(C_modul + cj*df*W) + DV + leje*df*W)./Ef;   % [kr/kWh]

%% Eget tilfælde
L0 = lcoe(c_jord);
[L_min, j] = min(L0);
fprintf('C_modul = %.0f kr, CRF = %.4f 1/år\n', C_modul, CRF);
fprintf('Laveste LCOE: %.3f kr/kWh ved d = %.2f m\n', L_min, df(j));
if j == numel(df)
    warning('Optimum ligger ved største kørte d. Det sande optimum kan ligge længere ude: sweep større d.');
elseif j == 1
    warning('Optimum ligger ved mindste kørte d. Sweep mindre d.');
end
disp(table(d, E, interp1(df, L0, d), 'VariableNames', {'d_m', 'E_kWh', 'LCOE_kr_kWh'}));

%% Figur 1: LCOE mod d for nogle forhold mellem jord- og modulpris
figure('Name', 'LCOE mod rækkeafstand');
hold on
for x = forhold
    Lx = lcoe(x*C_modul);
    [~, k] = min(Lx);
    h = plot(df, Lx);
    plot(df(k), Lx(k), 'o', 'Color', h.Color, 'HandleVisibility', 'off');
end
plot(df, L0, 'k', 'LineWidth', 1.5);
plot(df(j), L_min, 'ko', 'MarkerFaceColor', 'k', 'HandleVisibility', 'off');
grid on; xlabel('Rækkeafstand d [m]'); ylabel('LCOE [kr/kWh]');
legend([compose('c_{jord}/C_{modul} = %g m^{-2}', forhold), {'Egne parametre'}], 'Location', 'best');

%% Figur 2: optimal d mod forholdet c_jord/C_modul
x_fin = logspace(-4, -1, 200);
d_opt = zeros(size(x_fin));
for k = 1:numel(x_fin)
    [~, m] = min(lcoe(x_fin(k)*C_modul));
    d_opt(k) = df(m);
end
rand_ = d_opt >= d(end) | d_opt <= d(1);       % optimum ved kanten af det kørte interval
figure('Name', 'Optimal rækkeafstand');
semilogx(x_fin, d_opt, '-'); hold on
semilogx(x_fin(rand_), d_opt(rand_), 'r.');
xline(c_jord/C_modul, ':', 'Egne parametre');
grid on; xlabel('c_{jord}/C_{modul} [m^{-2}]'); ylabel('Optimal d [m]');
legend('Optimum', 'Ved kanten af sweepet (sandt optimum kan ligge udenfor)', 'Location', 'best');