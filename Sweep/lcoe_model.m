function [LCOE, a, b, kappa] = lcoe_model(d, E, W, prm)
%LCOE_MODEL  LCOE for ét typisk modul i et stort anlæg (uendelige rækker).
%   prm = lcoe_model()                          parametrene nedenfor
%   [LCOE, a, b, kappa] = lcoe_model(d, E, W)        med parametrene nedenfor
%   [LCOE, a, b, kappa] = lcoe_model(d, E, W, prm)   med andre parametre (fx følsomhed)
%   d     rækkeafstand [m] (vektor)
%   E     årsenergi pr. modul ved d [kWh/år] (samme størrelse som d)
%   W     modulets bredde langs rækken [m]
%
%   LCOE(d) = (a + b*d)/E(d)                                 [kr/kWh]
%   a     = CRF*C_modul + DV          omkostning, der ikke afhænger af d  [kr/år]
%   b     = CRF*c_jord*W              jord pr. meter rækkeafstand         [kr/(m år)]
%   kappa = CRF*c_jord/(CRF*C_modul + DV)                                 [1/m^2]
% Jorden pr. modul er A(d) = d*W. CRF (annuitetsfaktoren) fordeler
% investeringen ud på lige store årlige ydelser over levetiden. Det optimale
% d afhænger kun af kappa, og optimum opfylder E'(d)/E(d) = b/(a + b*d).
% Degradering og elpris er ikke med.

%% Parametre (kilder i lcoe_kilder.bib) - ret dem her
prm0.pris_Wp = 4.42;  % [kr/Wp]     systempris. IRENA 2025: 667 USD/kW x 6,621 kr/USD
prm0.DV_Wp   = 0.050; % [kr/Wp/år]  drift og vedligehold. IRENA, Europa 2024: 7,3 USD/kW/år
prm0.c_jord  = 17.7;  % [kr/m^2]    jordkøb
prm0.r       = 0.07;  % [-]         kalkulationsrente. Energistyrelsen (rentabilitetsvurdering)
prm0.n       = 25;    % [år]        levetid. Energistyrelsen (rentabilitetsvurdering)
prm0.P_stc   = 245;   % [Wp]        REC245PE

if nargin == 0                    % kun parametrene
    LCOE = prm0;
    return
end
if nargin < 4
    prm = prm0;
end

%% Model
CRF   = prm.r*(1 + prm.r)^prm.n/((1 + prm.r)^prm.n - 1);   % [1/år]
C_mod = prm.pris_Wp*prm.P_stc;                             % [kr/modul]
DV    = prm.DV_Wp*prm.P_stc;                               % [kr/modul/år]
a     = CRF*C_mod + DV;
b     = CRF*prm.c_jord*W;
kappa = b/(a*W);
LCOE  = (a + b*d)./E;
end
