%% IV-PV-figur fra simuleringen – gemmer PDF (rapport), FIG (redigering) og MAT (data)
% Kør efter simuleringen, så 'out' ligger i workspace.
% Ret kun 'navn' for hver ny konfiguration.

navn  = 'NYMT_MLT_3delstrenge_G250_G750_G500';
mappe = 'LabModelFigur';
if ~isfolder(mappe), mkdir(mappe); end
fil = fullfile(mappe, navn);

% Hent signaler fra simuleringen
V = out.Voltage.Data(:);
I = out.Current.Data(:);
P = out.Power.Data(:);

% Behold kun første kvadrant (fjerner halen, hvor I < 0 efter V_oc)
m = I >= 0;
V = V(m);  I = I(m);  P = P(m);

% Find maksimum power point
[Pmax, k] = max(P);
Vmp = V(k);
Imp = I(k);

guide = {':', 'Color', [0.45 0.45 0.45], 'LineWidth', 1, 'HandleVisibility', 'off'};

figure
set(gcf, 'Units', 'centimeters', 'Position', [2 2 14 9])

% --- Venstre akse: strøm ---
yyaxis left
hI = plot(V, I, 'LineWidth', 1.5, 'Tag', 'model_I'); hold on
plot([0 Vmp], [Imp Imp], guide{:})                         % Imp ud til venstre akse
plot(Vmp, Imp, 'ko', 'MarkerFaceColor', 'k', 'MarkerSize', 6, ...
    'HandleVisibility', 'off')
ylabel('Strøm I [A]')
ylim([0 10])

% --- Højre akse: effekt ---
yyaxis right
hP = plot(V, P, 'LineWidth', 1.5, 'Tag', 'model_P'); hold on
plot([Vmp Vmp], [0 Pmax], guide{:})                        % Vmp ned til x-aksen
plot([Vmp 40],  [Pmax Pmax], guide{:})                     % Pmax ud til højre akse
hM = plot(Vmp, Pmax, 'ko', 'MarkerFaceColor', 'r', 'MarkerSize', 7, 'Tag', 'model_MPP');
ylabel('Effekt P [W]')
ylim([0 260])

xlabel('Spænding V [V]')
xlim([0 40])
grid on

% Tekstboks med MPP-værdier (normaliserede aksekoordinater)
text(0.04, 0.74, sprintf('V_{mp} = %.2f V\nI_{mp} = %.2f A\nP_{max} = %.1f W', ...
    Vmp, Imp, Pmax), 'Units', 'normalized', 'VerticalAlignment', 'top', ...
    'BackgroundColor', 'w', 'EdgeColor', [0.6 0.6 0.6], 'Margin', 4, 'FontSize', 9)

% Legend kun med de ønskede objekter – ingen 'data1'
legend([hI hP hM], {'I', 'P', 'MPP'}, 'Location', 'south', ...
    'Orientation', 'horizontal', 'AutoUpdate', 'off')
hold off

fprintf('MPP: Vmp = %.2f V, Imp = %.2f A, Pmax = %.2f W\n', Vmp, Imp, Pmax);

% --- Gem ---
exportgraphics(gcf, [fil '.pdf'], 'ContentType', 'vector');   % til rapporten
savefig(gcf, [fil '.fig']);                                    % til senere redigering
save([fil '.mat'], 'V', 'I', 'P', 'Vmp', 'Imp', 'Pmax');       % til sammenligning med målinger
