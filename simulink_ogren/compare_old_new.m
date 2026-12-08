function compare_old_new()
%COMPARE_OLD_NEW  Yeni model (bms_v2) ile eski düz modeli (bms_twin_ekf) senaryo senaryo karşılaştırır.
%   Aynı girdiler, aynı gürültü tohumları -> tüm sinyaller birebir aynı olmalı.
%   Ayrıca Stateflow durum makinesinin (Operating mode) decision_logic durumuyla aynı olduğunu denetler.
%   Önkoşul: build_bms_v2 (bms_v2.slx), eski model C:\bitirme\simulink\bms_twin_ekf.slx.

addpath('C:\bitirme\simulink');
here = fileparts(mfilename('fullpath'));
sc = { ...
    'S1 open loop (Dec_on = 0)',         {};
    'S2 closed loop',                    {'Dec_on', 1};
    'S3 hot day + cooling fault',        {'Dec_on', 1, 'T_amb', 35, 'Ru_factor', 4};
    'S4 NTC open at 1200 s',             {'Dec_on', 1, 'Fault_mode', 3};
    'S5 CAN 0x101 lost 1 s at 600 s',    {'Dec_on', 1, 'Can_mode', 1, 'Can_msg', 1, 'Can_t', 600, 'Can_dur', 1};
    'S6 weak group, SOC0 = 40 %',        {'Dec_on', 1, 'Weak_on', 1, 'SOC0', 0.4};
    'S7 aged pack (Q 85 %, R 120 %)',    {'Dec_on', 1, 'Age_Q', 0.85, 'Age_R', 1.2}};
% eski To Workspace adı  <->  yeni logsout adı
map = {'log_vpack', 'V_pack'; 'log_tsurf', 'T_surf'; 'log_i', 'I_pack'; ...
       'log_soc_est', 'SOC_est'; 'log_tc_hat', 'Tc_hat'; 'log_rr', 'rr_hat'; 'log_can_ok', 'CAN_ok'; ...
       'log_iallow_dis', 'I_allow_dis'; 'log_iallow_chg', 'I_allow_chg'; 'log_psi', 'psi'; ...
       'log_cause', 'cause'; 'log_state', 'state'};

load_system('bms_twin_ekf');
load_system('bms_v2');
nsc = size(sc, 1);
res = zeros(nsc, size(map, 1));
chart_ok = true(nsc, 1);
fin = strings(nsc, 1);
for i = 1:nsc
    kv = sc{i, 2};
    % eski model: base workspace
    evalin('base', 'clear decision_logic; bms_init;');
    for j = 1:2:numel(kv), assignin('base', kv{j}, kv{j+1}); end
    o_old = sim('bms_twin_ekf');
    % yeni model: model workspace değişkenleri
    in = Simulink.SimulationInput('bms_v2');
    for j = 1:2:numel(kv), in = in.setVariable(kv{j}, kv{j+1}, 'Workspace', 'bms_v2'); end
    o_new = sim(in);
    L = o_new.logsout;
    for m = 1:size(map, 1)
        a = o_old.(map{m, 1})(:);
        b = sig(L, map{m, 2});
        n = min(numel(a), numel(b));
        res(i, m) = max(abs(a(1:n) - b(1:n)));
    end
    st  = sig(L, 'state');
    stl = sig(L, 'state_logic');
    chart_ok(i) = isequal(st, stl);
    soc = sig(L, 'SOC');
    fin(i) = sprintf('modes seen: %s, final SOC %.3f', strjoin(string(unique(st)'), ','), soc(end));
end

fprintf('\n=== bms_v2 (new, structured) vs bms_twin_ekf (old, flat): max |difference| ===\n');
fprintf('%-34s', 'scenario');
fprintf('%11s', map{:, 2});
fprintf('%9s\n', 'chart');
for i = 1:nsc
    fprintf('%-34s', sc{i, 1});
    fprintf('%11.1e', res(i, :));
    fprintf('%9s   %s\n', pf(chart_ok(i)), fin(i));
end
ok = all(res(:) < 1e-6) && all(chart_ok);
fprintf('Acceptance (all signals identical < 1e-6, Stateflow state = decision_logic state): %s\n', pf(ok));
T = array2table(res, 'VariableNames', map(:, 2)', 'RowNames', sc(:, 1));
T.chart_equal = chart_ok;
writetable(T, fullfile(here, 'compare_old_new.csv'), 'WriteRowNames', true);
end

function y = sig(L, name)
e = L.getElement(name);
if isa(e, 'Simulink.SimulationData.Dataset'), e = e.getElement(1); end
y = squeeze(e.Values.Data);
y = y(:);
end

function s = pf(b)
if b, s = 'PASS'; else, s = 'FAIL'; end
end
