function r = sweep_gem(out, info)
%SWEEP_GEM  PostSimFcn til parsim: køres på workeren efter hver kørsel.
%   Regner årsenergien og indstrålingen pr. celle ud, gemmer et lille
%   resultat i info.fil og returnerer det samme. Den store logning (G for
%   alle 52560 skridt) sendes dermed ikke tilbage til klienten.
r = info;
r.fejl = '';
if ~isempty(out.ErrorMessage)
    r.fejl = out.ErrorMessage;            % intet gemmes, så kørslen tages igen næste gang
    return
end

% Effekt: Pmax holdes over hvert tidsskridt
p = out.get('Pmax');
r.t    = p.Time(:);                       % [s]
r.Pmax = single(squeeze(p.Data));         % [W]
r.Pmax = r.Pmax(:);
r.E_kWh = sum(double(r.Pmax))*info.dt/3.6e6;

% Indstråling pr. celle over året [kWh/m^2]
g = squeeze(out.get('G').Data);
if size(g, 1) ~= 60, g = g.'; end
r.H_celle = sum(g, 2)*info.dt/3.6e6;

% Fejl fra pv_maks ligger i workerens base workspace
r.pv_fejl = [];
if evalin('base', 'exist(''pv_fejl'', ''var'')')
    r.pv_fejl = evalin('base', 'pv_fejl');
    evalin('base', 'clear pv_fejl');
end
r.n_fejl = numel(r.pv_fejl);
r.gemt   = datetime('now');

save(info.fil, '-struct', 'r');
end
