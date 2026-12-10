function [LCOE, a, b, kappa] = lcoe_model(p, d, E, W)
%LCOE_MODEL  LCOE for ét typisk modul i et stort anlæg (uendelige rækker).
%   [LCOE, a, b, kappa] = lcoe_model(p, d, E, W)
%   p     struct med parametrene
%           p.pris_Wp [kr/Wp]     systempris: modul, stativ, kabler, inverterandel, installation
%           p.DV_Wp   [kr/Wp/år]  drift og vedligehold
%           p.c_jord  [kr/m^2]    jordkøb (engangsinvestering)
%           p.r       [-]         kalkulationsrente
%           p.n       [år]        levetid
%           p.P_stc   [Wp]        modulets mærkeeffekt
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

CRF   = p.r*(1 + p.r)^p.n/((1 + p.r)^p.n - 1);   % [1/år]
C_mod = p.pris_Wp*p.P_stc;                       % [kr/modul]
DV    = p.DV_Wp*p.P_stc;                         % [kr/modul/år]
a     = CRF*C_mod + DV;
b     = CRF*p.c_jord*W;
kappa = b/(a*W);
LCOE  = (a + b*d)./E;
end