function check_bms_v2()
%CHECK_BMS_V2  Bloklarla kurulan Battery Pack'i battery_twin.m ve Python ikiziyle karşılaştırır.
%   Modelin SOC/T çıkışları da battery_twin.m gibi güncelleme SONRASI değerdir -> hepsi birebir.

addpath('C:\bitirme\simulink');
mdl = 'bms_v2';
load_system(mdl);
out = sim(mdl);
L   = out.logsout;
g   = @(n) squeeze(L.getElement(n).Values.Data);
vp = g('V_pack');  soc = g('SOC');  tc = g('T_core');  ts = g('T_surf');
ip = g('I_pack');
n  = numel(vp);

% battery_twin.m adım adım (aynı akım dizisi)
P = bms_param_struct();
clear battery_twin
vr = zeros(n,1); sr = vr; tcr = vr; tsr = vr;
for k = 1:n
    [vr(k), sr(k), tcr(k), tsr(k)] = battery_twin(ip(k), 25, 1, P.soc0, 0, 1, 1);
end
e_v  = max(abs(vp - vr)) * 1000;
e_s  = max(abs(soc - sr)) * 100;
e_tc = max(abs(tc - tcr));
e_ts = max(abs(ts - tsr));

ref = readtable('C:\bitirme\simulink\twin_reference.csv');
m   = min(n, height(ref));
e_py = max(abs(vp(1:m) - ref.v_pack(1:m))) * 1000;

fprintf('Steps: %d\n', n);
fprintf('vs battery_twin.m: V_pack %.2e mV, SOC %.2e %%, T_core %.2e K, T_surf %.2e K\n', ...
    e_v, e_s, e_tc, e_ts);
fprintf('vs Python twin  : V_pack %.3f mV\n', e_py);
fprintf('Final: V_pack %.2f V, SOC %.4f, T_core %.2f C\n', vp(end), soc(end), tc(end));
if e_v < 1, fprintf('PASS (V_pack < 1 mV)\n'); else, fprintf('FAIL\n'); end
end
