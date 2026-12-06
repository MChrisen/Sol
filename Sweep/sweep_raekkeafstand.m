%% SWEEP_RAEKKEAFSTAND  Årsmodellen (solpos) for en række rækkeafstande d, parallelt.
% Én kørsel pr. d plus én reference uden forreste række. Hver kørsel gemmer
% sit eget lille resultat i Resultater/ (se sweep_gem.m), så et afbrudt sweep
% kan startes igen: kørsler med en færdig fil springes over.
% Geometri og øvrige indstillinger tages fra init_params.m, så der kun er ét
% sted at ændre dem. Resultaterne vises med sweep_resultater.m.

%% Indstillinger
d_liste   = 1.0:0.5:5.0;     % rækkeafstande [m], vandret forkant til forkant
n_workers = 8;               % se test_workers.m
mdl       = 'solpos';        % årsmodellen
d_ref     = 1e6;             % "uendelig" afstand: ingen skygge, fuld himmel

%% Opsætning på klienten
rod = fileparts(fileparts(mfilename('fullpath')));   % repoets rod
cd(rod);  addpath(rod, fullfile(rod, 'Sweep'));
init_params                                          % samme parametre som workerne
mappe = fullfile(rod, 'Resultater');
if ~exist(mappe, 'dir'), mkdir(mappe); end

%% Én SimulationInput pr. rækkeafstand, færdige kørsler springes over
d_alle = [d_ref, d_liste];
clear in
n = 0;
for k = 1:numel(d_alle)
    [Pk, geok] = skygge_parametre('d', d_alle(k), 'orientering', orientering, ...
        'beta_p', beta_p, 'gamma_p', gamma_p, 'rho', rho, 'b0', b0, ...
        'c_celle', c_celle, 'p_celle', p_celle, 'm', m);
    if d_alle(k) == d_ref
        navn = 'ref';
    else
        navn = sprintf('d%05.0fmm', 1000*d_alle(k));
    end
    fil = fullfile(mappe, sprintf('sweep_%s_beta%g_%s.mat', orientering, beta_p, navn));
    if exist(fil, 'file')
        fprintf('Findes allerede, springes over: %s\n', fil);
        continue
    end
    info = struct('fil', fil, 'd', geok.d, 'GCR', geok.GCR, 'L', geok.L, 'W', geok.W, ...
                  'A_modul', geok.A_modul, 'orientering', orientering, 'beta_p', beta_p, ...
                  'reference', d_alle(k) == d_ref, 'dt', dt);
    n = n + 1;
    in(n) = Simulink.SimulationInput(mdl);                                    %#ok<SAGROW>
    in(n) = in(n).setVariable('P', Pk);
    in(n) = in(n).setModelParameter('StopTime', num2str(8760*3600 - dt));   % 52560 skridt
    in(n) = in(n).setPostSimFcn(@(out) sweep_gem(out, info));
end
if n == 0
    disp('Alle kørsler er færdige. Kør sweep_resultater.');
    return
end
fprintf('%d kørsler startes på %d workers.\n', n, n_workers);

%% Kør
pool = gcp('nocreate');
if isempty(pool) || pool.NumWorkers ~= n_workers
    delete(pool);
    parpool('Processes', n_workers);
end
tic
out = parsim(in, 'UseFastRestart', 'on', ...
    'SetupFcn', @() sweep_opsaetning(rod), ...
    'TransferBaseWorkspaceVariables', 'off', ...   % workerne kører selv init_params
    'ManageDependencies', 'off', ...               % samme disk: brug repoets filer direkte
    'StopOnError', 'off', 'ShowProgress', 'on', ...
    'ShowSimulationManager', 'on');               % fremdrift pr. kørsel
fprintf('Sweep færdigt på %.1f timer.\n', toc/3600);

%% Fejl
for i = 1:numel(out)
    if ~isempty(out(i).ErrorMessage)
        warning('Kørsel %d fejlede: %s', i, out(i).ErrorMessage);
    end
end
