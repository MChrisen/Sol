% Modul (fra Python) REC245PE fit
%IL_m  = 8.817834871778226;
%I0_m  = 7.892047644757799e-12;
%a_m   = 1.3385143590566657;
%Rs_m  = 0.3502783235015789;
%Rsh_m = 172.83271208360873;
%Rsh_m = 10e10;
%alpha_m = 0.002112; %A/K
Ns    = 60;

% Parametre fra måling-fit
IL_m  = 8.662874196;
I0_fit = 1.970411761e-08;   % I0 ved STC fra fittet, flyttet fra fittemperaturen med Eg = 1,121 eV
a_m   = 1.83324586;
Rs_m  = 0.3796199739;
Rsh_m = 296.5974308;
alpha_m = 0.002112; %A/K

Rsh_dark = 12.7;

% Effektivt båndgab, så modellens dVoc/dT = databladets -0,27 %/K (-0,100 V/K)
% i stedet for -0,185 V/K med siliciums 1,121 eV. SKAL være samme værdi som
% Eg_ref i +pv/solar_cell.ssc. I0_m flyttes, så kurven ved fittemperaturen
% (fitmålingen, T_fit) er uændret: I0 ved T_fit er den samme som før.
Eg_m  = 0.796877;           % [eV]
T_fit = 20.1;               % [degC] fitmålingens modultemperatur
kB_   = 8.617333262e-5;  Tr_ = 298.15;  Tf_ = T_fit + 273.15;
I0fak = @(Eg0) (Tf_/Tr_)^3*exp((Eg0/Tr_ - Eg0*(1 - 0.0002677*(Tf_ - Tr_))/Tf_)/kB_);
I0_m  = I0_fit*I0fak(1.121)/I0fak(Eg_m);   % = 1.5693e-08 A
clear kB_ Tr_ Tf_ I0fak

% En celle
IL_ref  = IL_m;
I0_ref  = I0_m;
a_ref   = a_m  / Ns;      % 0.  02439 V
Rs      = Rs_m / Ns;      % 0.00566 Ohm
Rsh_ref = Rsh_m / Ns;     
alpha   = alpha_m;

% Sweep parametre
T_sweep = 1;
V_oc = 37.2;
V_oc_single = 22.8/Ns;

% Celler
G_cell = 1000 * ones(Ns,1);
G_cell(34) = 250;
T_cell = 273.15 + 22.3915;

% Geometri mm.
beta_p      = 35;          % hældning
gamma_p     = 180;         % modulazimut, samme konvention som gamma_s (syd = 180)
d           = 2.0;         % rækkeafstand [m], vandret forkant til forkant (sweeppet overskriver P)
rho         = 0.20;        % albedo
b0          = 0.05;        % ASHRAE-koefficient
orientering = 'landskab';  % 'portraet' eller 'landskab'
c_celle     = 0.156;       % cellens sidelængde [m]
p_celle     = 0.159;       % pitch, celle + mellemrum [m]
m           = NaN;         % underkant -> første celle [m]


% Tid og vejrdata
dt = 600;                                                   % tidsskridt [s]
load('pvgis_data.mat', 't_k', 'Gh', 'Gbn', 'Gdh', 'Ta','v10','off');   % til lookup-tabellerne

% Alt til Celleindstråling-subsystemet
[P, geo] = skygge_parametre('d', d, 'orientering', orientering, ...
    'beta_p', beta_p, 'gamma_p', gamma_p, 'rho', rho, 'b0', b0, ...
    'c_celle', c_celle, 'p_celle', p_celle, 'm', m);


%Kald til cellemodel
load_system('SOLTEST');
set_param('SOLTEST', 'FastRestart', 'off');
% LoggingToFile skal være 'off': ellers kan Fast Restart ikke slås til, og
% hvert kald fra pv_maks kompilerer SOLTEST forfra (ca. 3,4 s i stedet for < 0,5 s).
set_param('SOLTEST', 'LoggingToFile', 'off');
set_param('SOLTEST', 'SignalLogging', 'off', 'InspectSignalLogs', 'off', ...
    'SaveOutput', 'off', 'SaveState', 'off', 'SaveFinalState', 'off', 'SimscapeLogType', 'none');
set_param('SOLTEST', 'FastRestart', 'on');
Simulink.sdi.clear;