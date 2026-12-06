%% SWEEP_RESULTATER  Tabel og figurer fra sweep_raekkeafstand.
% Læser alle Resultater/sweep_*.mat for den valgte orientering og hældning.
% Uendelige rækker: hvert modul står bag et andet, så resultatet gælder for
% et "typisk" modul inde i anlægget. Konkrete anlæg: se anlaeg_energi.m.
orientering = 'landskab';
beta_p      = 35;

rod   = fileparts(fileparts(mfilename('fullpath')));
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

%% Nøgletal pr. rækkeafstand
d        = [R.d].';
E        = [R.E_kWh].';                              % ét skygget modul [kWh/år]
H        = arrayfun(@(r) mean(r.H_celle), R).';      % middel over cellerne [kWh/m^2]
tab      = 100*(1 - E/ref.E_kWh);                    % elektrisk tab mod uskygget [%]
tab_H    = 100*(1 - H/mean(ref.H_celle));            % tab i indstråling alene [%]
E_jord   = E./(d.*[R.W].');                          % pr. jordareal [kWh/m^2/år]
E_modul  = E./[R.A_modul].';                         % pr. modulareal [kWh/m^2/år]
n_fejl   = [R.n_fejl].';

T = table(d, [R.GCR].', E, tab, tab_H, tab - tab_H, E_jord, E_modul, n_fejl, ...
    'VariableNames', {'d_m', 'GCR', 'E_kWh', 'Tab_pct', 'Tab_indstr_pct', ...
    'Mismatch_pct', 'E_jord_kWh_m2', 'E_modul_kWh_m2', 'Fejl'});
fprintf('\n%s, beta = %g°. Reference (ingen skygge): %.1f kWh/år = %.1f kWh/m^2 modul\n', ...
    orientering, beta_p, ref.E_kWh, ref.E_kWh/ref.A_modul);
disp(T)
if any(n_fejl), warning('pv_maks fejlede i nogle skridt (kolonnen Fejl). Se pv_fejl i filerne.'); end

%% Figurer mod rækkeafstand
figure('Name', 'Sweep af rækkeafstand');
tiledlayout(3, 1);

nexttile
plot(d, tab, '-o', d, tab_H, '--s'); grid on
ylabel('Tab [%]');
legend('Elektrisk (cellemodel)', 'Indstråling alene', 'Location', 'northeast');
title(sprintf('%s, \\beta = %g°', orientering, beta_p));

nexttile
plot(d, E_jord, '-o'); grid on
ylabel('kWh/(m^2 jord · år)');

nexttile
plot(d, E_modul, '-o'); hold on
yline(ref.E_kWh/ref.A_modul, ':', 'Uskygget');
grid on
ylabel('kWh/(m^2 modul · år)');
xlabel('Rækkeafstand d [m]');
