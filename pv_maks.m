function Pmax = pv_maks(G, T)
%PV_MAKS  Kører cellemodellen med indstrålingen G (60x1) og celletemperaturen
%   T [K] og returnerer maks effekt [W]. Fejlede kørsler gemmes i base
%   workspace i 'pv_fejl', så de kan genskabes bagefter.
Pmax = 0;
if mean(G) < 10                    % lav indstråling: effekten er ubetydelig
    return
end
assignin('base', 'G_cell', G);
assignin('base', 'T_cell', T);
try
    out = sim('SOLTEST');
catch ME
    fejl = struct('G', G, 'T', T, 'besked', ME.message);
    if evalin('base', 'exist(''pv_fejl'', ''var'')')
        fejl = [evalin('base', 'pv_fejl'), fejl];
    end
    assignin('base', 'pv_fejl', fejl);
    warning('pv_maks: cellemodellen fejlede (mean(G) = %.1f, T = %.1f K)', mean(G), T);
    return                         % Pmax = 0 for dette tidsskridt
end
v = out.Voltage;  i = out.Current;
if isa(v, 'timeseries'), v = v.Data; i = i.Data; end
p  = v.*i;
ok = v >= 0 & i >= 0 & i <= 1.2*max(G)/1000*8.7;
if any(ok), Pmax = max(p(ok)); end
if Pmax > 300
    warning('pv_maks: urealistisk Pmax = %.3g W (mean(G) = %.1f, T = %.1f K)', Pmax, mean(G), T);
end
end