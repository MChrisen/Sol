function [G, f, h_s] = celle_indstraaling(P, a_s, g_s, G_h, G_bn, G_dh)
%CELLE_INDSTRAALING  Indstråling pr. celle for mange tidsskridt på én gang.
%   Samme formler som MATLAB Function-blokkene i solpos.slx (blok_indfald,
%   blok_skygge, blok_celleG_b/_d/_r), bare vektoriseret over tiden, så
%   efterbehandlingen kan genskabe G uden at køre modellen igen.
%   P            struct fra skygge_parametre
%   a_s, g_s     solhøjde og solazimut [grader], N x 1
%   G_h, G_bn, G_dh  vejrdata på samme tidspunkter [W/m^2], N x 1
%   G   60 x N   indstråling pr. celle [W/m^2]
%   f   60 x N   skygget andel pr. celle (0-1)
%   h_s  1 x N   skyggehøjde på modulet [m]
a_s = a_s(:).';  g_s = g_s(:).';
G_h = G_h(:).';  G_bn = G_bn(:).';  G_dh = G_dh(:).';

% Infaldsvinkel (blok_indfald)
cos_th  = sind(a_s)*cosd(P.beta_p) + cosd(a_s)*sind(P.beta_p).*cosd(g_s - P.gamma_p);
direkte = a_s > 0 & cos_th > 0;
K = zeros(size(a_s));
K(direkte) = max(0, 1 - P.b0*(1./cos_th(direkte) - 1));

% Skyggehøjde og skygget andel (blok_skygge)
h_s = zeros(size(a_s));
h_s(direkte) = max(0, P.L - P.d*sind(a_s(direkte))./cos_th(direkte));
f = min(max((h_s - P.u_lo)./(P.u_hi - P.u_lo), 0), 1);      % 60 x N

% De tre bidrag (blok_celleG_b, _d, _r) og summen (blok_celleG)
G_b = (1 - f).*(direkte.*K.*G_bn.*cos_th);
G_d = P.Fd*G_dh;
G_r = P.rho*G_h*(1 - cosd(P.beta_p))/2;
G   = G_b + G_d + G_r;
end
