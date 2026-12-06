function a = anlaeg_energi(r, r_ref, N_r, n)
%ANLAEG_ENERGI  Skalerer sweep-resultatet op til et konkret anlæg.
%   a = anlaeg_energi(r, r_ref, N_r, n)
%   r     resultat for én rækkeafstand (en fil fra Resultater/, indlæst med load)
%   r_ref referencekørslen (ingen skygge)
%   N_r   antal rækker
%   n     antal moduler pr. række
%   Forreste række skygges ikke og ser hele himlen, så den giver præcis
%   referencens energi. De øvrige N_r-1 rækker giver r.E_kWh pr. modul.
%   Kanteffekter for enderne af rækkerne er ikke med (uendeligt lange rækker).
%   Jordarealet er (N_r-1) rækkeafstande plus den bageste rækkes vandrette
%   dybde L*cos(beta).
E_tot  = n*(r_ref.E_kWh + (N_r - 1)*r.E_kWh);           % [kWh/år]
A_jord = n*r.W*((N_r - 1)*r.d + r.L*cosd(r.beta_p));     % [m^2]
a = struct('E_kWh', E_tot, 'A_jord_m2', A_jord, ...
           'E_jord_kWh_m2', E_tot/A_jord, ...
           'E_modul_kWh_m2', E_tot/(N_r*n*r.A_modul), ...
           'Tab_pct', 100*(1 - E_tot/(N_r*n*r_ref.E_kWh)));
end
