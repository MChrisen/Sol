function sweep_opsaetning(rod)
%SWEEP_OPSAETNING  SetupFcn til parsim: køres én gang på hver worker.
%   Giver workeren sin egen cache-mappe (så workerne ikke skriver i samme
%   slprj), går til repoets rod og kører init_params i workerens base
%   workspace. Dermed har workeren cellemodellens parametre, vejrdata og
%   SOLTEST indlæst med Fast Restart, præcis som på klienten.
cache = tempname;  mkdir(cache);
Simulink.fileGenControl('set', 'CacheFolder', cache, 'CodeGenFolder', cache);
cd(rod);
addpath(rod, fullfile(rod, 'Sweep'));
evalin('base', 'init_params');
end
