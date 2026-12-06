%% TEST_WORKERS  Hvor mange workers giver flest årskørsler pr. time?
% Kører én uge midt i juni med N kørsler på N workers for hvert N og regner
% om til hele årskørsler pr. time. Juni har flere soltimer end årets middel,
% så tallene er konservative. Det er sammenligningen mellem N, der tæller. Hold øje med hukommelsen i Aktivitetsmonitor
% imens: begynder macOS at swappe, er N for stort.
N_liste = [2 4 6 8 10];
dage    = 7;
mdl     = 'solpos';

rod = fileparts(fileparts(mfilename('fullpath')));
cd(rod);  addpath(rod, fullfile(rod, 'Sweep'));
init_params
t0 = 168*86400;                                     % 18. juni kl. 00 UTC

res = zeros(numel(N_liste), 2);
for j = 1:numel(N_liste)
    N = N_liste(j);
    delete(gcp('nocreate'));
    parpool('Processes', N);
    fetchOutputs(parfevalOnAll(@sweep_opsaetning, 0, rod));   % opsætning uden for tidtagningen
    clear in
    for k = 1:N
        in(k) = Simulink.SimulationInput(mdl);       %#ok<SAGROW>
        in(k) = in(k).setVariable('P', P);
        in(k) = in(k).setModelParameter('StartTime', num2str(t0), ...
            'StopTime', num2str(t0 + dage*86400 - dt));
    end
    tic
    out = parsim(in, 'UseFastRestart', 'on', 'TransferBaseWorkspaceVariables', 'off', ...
        'ManageDependencies', 'off', 'ShowProgress', 'off', ...
        'ShowSimulationManager', 'on');            % fremdrift pr. kørsel
    t = toc;
    if any(~cellfun(@isempty, {out.ErrorMessage})), error(out(1).ErrorMessage); end
    res(j, :) = [t, N*(dage/365)/(t/3600)];
    fprintf('%2d workers: %5.0f s pr. uge-kørsel, ca. %.2f årskørsler pr. time\n', N, t, res(j, 2));
end
delete(gcp('nocreate'));
disp(table(N_liste.', res(:, 1), res(:, 2), 'VariableNames', {'Workers', 'Tid_s', 'Aar_pr_time'}));
