function test_chart_vectors()
%TEST_CHART_VECTORS  Stateflow "Operating mode" durum makinesini karar mantığının birim test vektörleriyle sınar.
%   1) decision_vectors.csv (Python twin/test_decision_unit.py) decision_core'a verilir:
%      durum = Python durumu olmalı; aynı anda want/hard dizileri toplanır.
%   2) Bu diziler bms_v2'deki chart'ın kopyasına (test düzeneği chart_harness) verilir;
%      chart'ın durumu her örnekte beklenen durumla aynı olmalı. Her test parçası ayrı koşulur
%      (CSV'deki reset = ECU yeniden başlatma).

addpath('C:\bitirme\simulink');
here = fileparts(mfilename('fullpath'));
addpath(here);
V = readtable('C:\bitirme\simulink\decision_vectors.csv');
n = height(V);
want = zeros(n, 1); hard = want; s_core = want;
for k = 1:n
    if V.reset(k), clear decision_core; end
    [s_core(k), ~, ~, ~, ~, ~, ~, ~, ~, ~, want(k), hard(k)] = decision_core(V.I_meas(k), V.V_min(k), ...
        V.V_max(k), V.Tc_hat(k), V.Ts_hat(k), V.Ru_hat(k), V.SOC_est(k), V.bias_est(k), V.T_valid(k), ...
        V.I_valid(k), V.CAN_ok(k), V.T_meas(k), V.T_amb(k), V.T_anom(k), V.k_R(k), V.soh_c(k));
end
clear decision_core
d_core = sum(s_core ~= V.state);

% test düzeneği: From Workspace -> chart kopyası -> To Workspace
h = 'chart_harness';
if bdIsLoaded(h), close_system(h, 0); end
new_system(h);
load_system('bms_v2');
add_block('simulink/Sources/From Workspace', [h '/want'], 'VariableName', 'want_ts', ...
    'SampleTime', '0.1', 'Interpolate', 'off', 'OutputAfterFinalValue', 'Holding final value', 'Position', [40 40 120 70]);
add_block('simulink/Sources/From Workspace', [h '/hard'], 'VariableName', 'hard_ts', ...
    'SampleTime', '0.1', 'Interpolate', 'off', 'OutputAfterFinalValue', 'Holding final value', 'Position', [40 100 120 130]);
add_block('bms_v2/BMS/Operating mode', [h '/Operating mode'], 'Position', [200 50 320 130]);
add_block('simulink/Sinks/To Workspace', [h '/st'], 'VariableName', 'st_out', ...
    'SaveFormat', 'Array', 'Position', [380 75 440 105]);
add_line(h, 'want/1', 'Operating mode/1');
add_line(h, 'hard/1', 'Operating mode/2');
add_line(h, 'Operating mode/1', 'st/1');
set_param(h, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', 'FixedStep', '0.1', ...
    'ReturnWorkspaceOutputs', 'on');

starts = [find(V.reset ~= 0); n + 1];
if starts(1) ~= 1, starts = [1; starts]; end
s_chart = zeros(n, 1);
for j = 1:numel(starts) - 1
    idx = starts(j):starts(j+1) - 1;
    t = (0:numel(idx) - 1)' * 0.1;
    in = Simulink.SimulationInput(h);
    in = in.setVariable('want_ts', timeseries(want(idx), t));
    in = in.setVariable('hard_ts', timeseries(hard(idx), t));
    in = in.setModelParameter('StopTime', num2str(t(end)));
    o = sim(in);
    s_chart(idx) = o.st_out(1:numel(idx));
end
close_system(h, 0);
d_chart = sum(s_chart ~= V.state);
bad = find(s_chart ~= V.state);
for b = bad(:)'
    fprintf('  mismatch row %d (test %s): expected %d, chart %d, want %d, hard %d\n', b, string(V.test(b)), ...
        V.state(b), s_chart(b), want(b), hard(b));
end

fprintf('\n=== Stateflow operating-mode chart vs unit-test vectors (%d samples, %d segments) ===\n', ...
    n, numel(starts) - 1);
fprintf('decision_core state vs Python : %d mismatches\n', d_core);
fprintf('Stateflow chart state vs Python: %d mismatches\n', d_chart);
fprintf('Transitions exercised: %s\n', strjoin(compose('%d->%d', unique([V.state(1:end-1) V.state(2:end)], 'rows')), ', '));
if d_core == 0 && d_chart == 0, fprintf('PASS\n'); else, fprintf('FAIL\n'); end
end
