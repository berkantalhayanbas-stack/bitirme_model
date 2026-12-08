function build_bms_v2()
%BUILD_BMS_V2  bms_v2.slx modelini sıfırdan, düzenli ve renkli kurar.
%   Eski düz model (simulink/build_bms_model.m, ~70 blok tek seviyede) ile AYNI hesabı yapar,
%   ama dört alt sistemde, renkli alanlar ve açıklama notlarıyla:
%     Driver - Scenario (turuncu) -> Battery Pack (mavi) -> Sensors - CAN (gri) -> BMS (yeşil)
%     BMS'in izin verdiği akım 1 adım gecikmeyle (CAN 0x201) sürücüye geri döner: kapalı çevrim.
%   Battery Pack gerçek bloklarla kurulur (battery_twin.m ile birebir); BMS algoritmaları
%   eski modeldeki .m dosyalarını çağıran MATLAB Function blokları (ECU'ya taşınan kodla aynı).
%   Doğrulama: check_bms_v2 (ikiz), compare_old_new (eski modelle senaryo senaryo).
%   Renk kuralı: rol renkleri; kırmızı/sarı yalnız BMS durumları için ayrılmıştır.

mdl  = 'bms_v2';
here = fileparts(mfilename('fullpath'));
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl);
load_system(mdl);

%% decision_logic.m -> decision_core.m (aynı kod + Stateflow'un girdileri want, hard)
make_decision_core(here);

%% Model Workspace: eski modelle aynı senaryo değişkenleri (bms_init.m)
mws = get_param(mdl, 'ModelWorkspace');
mws.DataSource = 'MATLAB Code';
mws.MATLABCode = sprintf([ ...
    '%% Tüm parametreler ve senaryo değişkenleri eski modelle aynı kaynaktan.\n' ...
    '%% Senaryo değiştirmek için: Simulink.SimulationInput + setVariable(..., ''Workspace'', ''bms_v2'')\n' ...
    'addpath(''C:\\bitirme\\simulink'');\n' ...
    'bms_init;   %% P, drive_ts, T_amb, Ru_factor, SOC0, Weak_on, Dec_on, Fault_*, Can_*, ...\n']);
mws.reload;

ref = readtable('C:\bitirme\simulink\twin_reference.csv');
set_param(mdl, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', ...
    'FixedStep', 'P.Ts', 'StopTime', num2str(ref.t(end)), ...
    'ReturnWorkspaceOutputs', 'on', 'SignalLogging', 'on', ...
    'SignalLoggingName', 'logsout');

%% Üst seviye
drv = sub(mdl, 'Driver - Scenario', [ 80 140 240 320], 'orange');
bat = sub(mdl, 'Battery Pack',      [360 140 520 360], 'lightBlue');
sen = sub(mdl, 'Sensors - CAN',     [640 140 800 360], 'gray');
bms = sub(mdl, 'BMS',               [920 140 1080 360], 'green');

build_driver(drv);
build_battery(bat);
build_sensors(sen);
build_bms(bms);

ln(mdl, 'Driver - Scenario/1', 'Battery Pack/1', 'I_pack');
ln(mdl, 'Driver - Scenario/2', 'Battery Pack/2', 'T_amb');
ln(mdl, 'Driver - Scenario/3', 'Battery Pack/3', 'Ru_factor');
ln(mdl, 'Driver - Scenario/1', 'Sensors - CAN/1');
ln(mdl, 'Battery Pack/1', 'Sensors - CAN/2', 'V_pack');
ln(mdl, 'Battery Pack/2', 'Sensors - CAN/3', 'T_surf');
ln(mdl, 'Battery Pack/3', 'Sensors - CAN/4', 'V_cell_min');
ln(mdl, 'Battery Pack/4', 'Sensors - CAN/5', 'V_cell_max');
ln(mdl, 'Sensors - CAN/1', 'BMS/1', 'can');
goto(mdl, 'T_amb', [270 245 320 261]);
ln(mdl, 'Driver - Scenario/2', 'goto T_amb/1');
from(mdl, 'T_amb', [850 293 900 309]);
ln(mdl, 'from T_amb/1', 'BMS/2');

% Kapalı çevrim: BMS'in izin verdiği akım bir adım sonra sürücüye ulaşır
blk(mdl, 'simulink/Discrete/Unit Delay', 'CAN 0x201 (1 step)', [640 410 700 450], ...
    'InitialCondition', '[I_allow_dis; I_allow_chg]*(1-Dec_on)', 'SampleTime', 'P.Ts', ...
    'Orientation', 'left', 'BackgroundColor', 'green');
ln(mdl, 'BMS/1', 'CAN 0x201 (1 step)/1', 'I_allow');
ln(mdl, 'CAN 0x201 (1 step)/1', 'Driver - Scenario/1', 'I_allow_prev');

% Durum göstergesi ve iki karşılaştırma Scope'u
blk(mdl, 'simulink/Sinks/Display', 'BMS state', [1160 235 1240 265], 'BackgroundColor', 'green');
area(mdl, 'Monitoring: truth (blue) vs BMS estimate (green)', [620 500 1340 660], 'gray');
ln(mdl, 'BMS/2', 'BMS state/1', 'state');
blk(mdl, 'simulink/Signal Routing/Bus Selector', 'truth sel', [580 540 585 600], ...
    'OutputSignals', 'SOC,T_core');
ln(mdl, 'Battery Pack/5', 'truth sel/1', 'truth');
blk(mdl, 'simulink/Signal Routing/Bus Selector', 'est sel', [1120 540 1125 600], ...
    'OutputSignals', 'SOC_est,Tc_hat');
ln(mdl, 'BMS/3', 'est sel/1', 'est');
blk(mdl, 'simulink/Sinks/Scope', 'SOC: true vs EKF', [1220 520 1260 560], 'NumInputPorts', '2');
blk(mdl, 'simulink/Sinks/Scope', 'T_core: true vs observer', [1220 590 1260 630], 'NumInputPorts', '2');
ln(mdl, 'truth sel/1', 'SOC: true vs EKF/1');
ln(mdl, 'est sel/1', 'SOC: true vs EKF/2');
ln(mdl, 'truth sel/2', 'T_core: true vs observer/1');
ln(mdl, 'est sel/2', 'T_core: true vs observer/2');

note(mdl, ['BMS digital twin + ECU algorithms  (19S12P pack, LG INR21700 M50T, Ts = 0.1 s)' newline ...
    'Signal flow left to right: driver demand -> battery physics -> sensors/CAN bus -> BMS.' newline ...
    'Closed loop: the BMS decides the allowed current; it reaches the driver one step later (CAN 0x201).' newline ...
    'Colors = roles: orange driver, blue battery (truth), gray measurement, green BMS (ECU code).'], ...
    [80 20], 700);
note(mdl, ['The BMS only sees the gray CAN signals, never the blue truth.' newline ...
    'The scopes compare truth with what the BMS estimates.'], [620 680], 400);

% Loglanan sinyaller (40 To Workspace bloğu yerine signal logging -> out.logsout)
logp(mdl, 'Driver - Scenario', 1);
for p = 1:4, logp(mdl, 'Battery Pack', p); end
logp(bat, 'Average cell', 3);          % SOC
logp(bat, 'Thermal', 1);               % T_core
logp(bat, 'Series string', 4);         % SOC_weak

% Yardımcı blokların adlarını gizle (Goto/From etiketi, sabit değeri zaten ikonda yazar)
for bt = {'Goto', 'From', 'BusSelector', 'Terminator', 'Constant', 'Mux', 'Demux', 'Sum', 'Product', 'MinMax'}
    hs = find_system(mdl, 'LookUnderMasks', 'all', 'FindAll', 'on', 'Type', 'block', 'BlockType', bt{1});
    for k = 1:numel(hs), set_param(hs(k), 'ShowName', 'off'); end
end

% Tez yazı tipi (LaTeX: Latin Modern). Simulink OTF kullanıcı fontunu çizemezse yedek fonta
% düşer; tez şekilleri export_bms_v2_figures ile SVG üzerinden LM Roman 10'a çevrilir.
apply_font(mdl, 'LM Roman 10');

% Alt sistem ikonlarında içerik önizlemesi kapalı (port adları okunur kalsın)
ss = find_system(mdl, 'LookUnderMasks', 'all', 'BlockType', 'SubSystem');
for k = 1:numel(ss), set_param(ss{k}, 'ContentPreviewEnabled', 'off'); end

save_system(mdl, fullfile(here, [mdl '.slx']));
fprintf('bms_v2 kuruldu: %s\n', fullfile(here, [mdl '.slx']));
end

%% ===================== Driver - Scenario =====================
function build_driver(s)
clear_sub(s);
in(s, 'I_allow_prev', 1, [40 213 70 227]);

area(s, 'Driver demand', [20 20 300 140], 'orange');
blk(s, 'simulink/Sources/From Workspace', 'Drive cycle', [50 60 150 100], ...
    'VariableName', 'drive_ts', 'SampleTime', 'P.Ts', 'Interpolate', 'off', ...
    'OutputAfterFinalValue', 'Holding final value');

area(s, 'Inverter current limit (obeys the BMS)', [20 170 560 300], 'orange');
blk(s, 'simulink/Signal Routing/Demux', 'dis | chg', [130 200 135 240], 'Outputs', '2');
mfn(s, 'Current limiter', [340 185 480 285], ...
    'function [I_pack, limited] = lim_blk(I_dem, I_allow_dis, I_allow_chg)', ...
    '[I_pack, limited] = current_limiter(I_dem, I_allow_dis, I_allow_chg);');
set_param([s '/Current limiter'], 'BackgroundColor', 'orange');   % inverter: sürücü tarafı

area(s, 'Environment', [20 330 300 460], 'orange');
blk(s, 'simulink/Sources/Constant', 'Ambient', [60 360 140 390], 'Value', 'T_amb', 'SampleTime', 'P.Ts');
blk(s, 'simulink/Sources/Constant', 'Cooling factor', [60 410 140 440], 'Value', 'Ru_factor', 'SampleTime', 'P.Ts');
blk(s, 'simulink/Sinks/Terminator', 'lim flag', [520 225 535 240]);

out(s, 'I_pack',    1, [620 103 650 117]);
out(s, 'T_amb',     2, [620 368 650 382]);
out(s, 'Ru_factor', 3, [620 418 650 432]);
ln(s, 'Drive cycle/1', 'Current limiter/1', 'I_dem');
ln(s, 'I_allow_prev/1', 'dis | chg/1');
ln(s, 'dis | chg/1', 'Current limiter/2', 'I_allow_dis');
ln(s, 'dis | chg/2', 'Current limiter/3', 'I_allow_chg');
ln(s, 'Current limiter/1', 'I_pack/1', 'I_pack');
ln(s, 'Current limiter/2', 'lim flag/1', 'limited');
ln(s, 'Ambient/1', 'T_amb/1', 'T_amb');
ln(s, 'Cooling factor/1', 'Ru_factor/1', 'Ru_factor');
note(s, ['The driver asks for I_dem (recorded drive cycle, + = discharge).' newline ...
    'The inverter clips it to the limits the BMS sent last step.' newline ...
    'Scenario knobs (model workspace): T_amb, Ru_factor (cooling fault), Dec_on.'], [20 490], 540);
end

%% ===================== Battery Pack =====================
function build_battery(s)
% Geri beslemeler (ocv, v_cell -> Thermal, T_core_k -> hücreler) ve gerçek durum bus'ı
% Goto/From etiketleriyle taşınır: alanların üstünden geçen dolambaçlı hat yok.
clear_sub(s);
in(s, 'I_pack',    1, [30 103 60 117]);
in(s, 'T_amb',     2, [30 553 60 567]);
in(s, 'Ru_factor', 3, [30 593 60 607]);

blk(s, 'simulink/Math Operations/Gain', 'Cell current', [90 95 140 125], 'Gain', '1/P.Np');
ln(s, 'I_pack/1', 'Cell current/1');

area(s, 'Cells (2-RC Thevenin)', [170 30 580 360], 'lightBlue');
cell_sub(s, 'Average cell', [300 70 460 170], 'Age_R', 'Age_Q', 'Age_R');
cell_sub(s, 'Weak group',   [300 230 460 330], 'P.weak_r*Age_R', 'P.weak_cap*Age_Q', 'Age_R');
from(s, 'T_core_k', [220 137 280 153]);
from(s, 'T_core_k', [220 297 280 313]);
goto(s, 'ocv', [490 112 540 128]);
goto(s, 'SOC', [490 160 540 176]);
blk(s, 'simulink/Sinks/Terminator', 'unused ocv', [490 272 505 288]);

area(s, 'Thermal (2 nodes)', [170 420 580 680], 'lightBlue');
thermal_sub(s, 'Thermal', [330 480 470 640]);
from(s, 'ocv',    [250 514 300 530]);
from(s, 'v_cell', [250 546 300 562]);
goto(s, 'T_core',   [500 499 560 515]);
goto(s, 'T_core_k', [500 595 560 611]);

area(s, 'Pack (19S12P)', [620 30 920 360], 'lightBlue');
string_sub(s, 'Series string', [680 90 840 300]);
goto(s, 'v_cell', [560 40 610 56]);

ln(s, 'Cell current/1', 'Average cell/1', 'i_cell');
ln(s, 'Cell current/1', 'Weak group/1');
ln(s, 'Cell current/1', 'Thermal/1');
ln(s, 'from T_core_k/1', 'Average cell/2');
ln(s, 'from T_core_k1/1', 'Weak group/2');
ln(s, 'Average cell/2', 'goto ocv/1');
ln(s, 'Weak group/2', 'unused ocv/1');
ln(s, 'from ocv/1', 'Thermal/2');
ln(s, 'from v_cell/1', 'Thermal/3');
ln(s, 'T_amb/1', 'Thermal/4');
ln(s, 'Ru_factor/1', 'Thermal/5');
ln(s, 'Thermal/1', 'goto T_core/1', 'T_core');
ln(s, 'Thermal/3', 'goto T_core_k/1');
ln(s, 'Average cell/1', 'Series string/1', 'v_cell');
ln(s, 'Average cell/1', 'goto v_cell/1');
ln(s, 'Weak group/1', 'Series string/2', 'v_weak');
ln(s, 'Average cell/3', 'Series string/3', 'SOC');
ln(s, 'Average cell/3', 'goto SOC/1');
ln(s, 'Weak group/3', 'Series string/4', 'soc_weak');

blk(s, 'simulink/Signal Routing/Bus Creator', 'True states', [1000 430 1005 530], 'Inputs', '3');
fs = from(s, 'SOC',    [920 437 970 453]);
ft = from(s, 'T_core', [920 472 970 488]);
outs = {'V_pack', 'T_surf', 'V_cell_min', 'V_cell_max', 'truth'};
ys   = [113 553 173 233 473];
for k = 1:5, out(s, outs{k}, k, [1060 ys(k) 1090 ys(k)+14]); end
ln(s, 'Series string/1', 'V_pack/1', 'V_pack');
ln(s, 'Thermal/2', 'T_surf/1', 'T_surf');
ln(s, 'Series string/2', 'V_cell_min/1', 'V_cell_min');
ln(s, 'Series string/3', 'V_cell_max/1', 'V_cell_max');
ln(s, [fs '/1'], 'True states/1', 'SOC');
ln(s, [ft '/1'], 'True states/2', 'T_core');
ln(s, 'Series string/4', 'True states/3', 'SOC_weak');
ln(s, 'True states/1', 'truth/1', 'truth');
note(s, ['TRUTH MODEL (the "real" battery). Equations = battery_twin.m = Python twin;' newline ...
    'check_bms_v2 proves V_pack matches to < 1e-9 mV.' newline ...
    'One cell model is used twice: the average cell and one weak series group' newline ...
    '(mask: resistance x1.2, capacity x0.9). Weak_on = 1 puts the weak group in the string.' newline ...
    'Temperature feeds back: hotter cell -> lower R0, R1, R2 (Arrhenius).' newline ...
    'Tags [ocv], [v_cell], [T_core_k], [SOC], [T_core] carry the feedback signals.'], [170 710], 620);
end

%% ---- Hücre: SOC, OCV, R0, iki RC dalı ----
function cell_sub(parent, name, pos, kR, kQ, kT)
% kR: direnç ölçeği, kQ: kapasite ölçeği, kT: RC zaman sabiti ölçeği (zayıf grupta
% zaman sabitleri ortalama hücreyle aynı, yalnız dirençler büyür: battery_twin.m)
s = sub(parent, name, pos, 'lightBlue');
clear_sub(s);
in(s, 'i_cell', 1, [30 133 60 147]);
in(s, 'T_core', 2, [30 383 60 397]);

area(s, 'Coulomb counting', [90 20 520 130], 'lightBlue');
blk(s, 'simulink/Math Operations/Gain', 'dSOC gain', [120 50 190 80], 'Gain', '-1/(3600*P.Q_Ah*kQ)');
blk(s, 'simulink/Discrete/Discrete-Time Integrator', 'SOC state', [250 45 310 85], ...
    'IntegratorMethod', 'Integration: Forward Euler', 'InitialCondition', 'SOC0', 'SampleTime', 'P.Ts');
blk(s, 'simulink/Math Operations/Gain', 'x Ts', [330 95 370 113], 'Gain', 'P.Ts');
blk(s, 'simulink/Math Operations/Sum', 'SOC next', [420 55 440 85], 'Inputs', '++', 'IconShape', 'round');
goto(s, 'soc_k', [330 25 380 41]);

area(s, 'Open-circuit voltage + R0', [90 160 520 340], 'lightBlue');
from(s, 'soc_k', [180 182 230 198]);
from(s, 'soc_k', [120 247 170 263]);
from(s, 'T_k',   [120 272 170 288]);
blk(s, 'simulink/Lookup Tables/1-D Lookup Table', 'OCV(SOC)', [260 170 320 210], ...
    'Table', 'P.ocv_tab', 'BreakpointsForDimension1', 'P.soc_tab', 'ExtrapMethod', 'Clip');
blk(s, 'simulink/Signal Routing/Mux', 'Mux', [200 245 205 295], 'Inputs', '2');
blk(s, 'simulink/User-Defined Functions/Fcn', 'R0(SOC,T)', [240 255 340 285], ...
    'Expr', 'kR*P.r0*exp(P.ea_r0/P.Rgas*(1/(u(2)+273.15)-1/298.15))*(1+0.6*exp(-u(1)/0.08))');
blk(s, 'simulink/Math Operations/Product', 'R0 drop', [400 275 430 305]);
from(s, 'i', [330 297 370 313]);

area(s, 'RC branches (diffusion)', [90 360 520 570], 'lightBlue');
rc_sub(s, 'RC1 (fast)', [260 390 370 450], 'P.r1', 'P.c1', 'P.ea_r1');
rc_sub(s, 'RC2 (slow)', [260 480 370 540], 'P.r2', 'P.c2', 'P.ea_r2');
from(s, 'i',   [180 397 220 413]);
from(s, 'T_k', [180 427 220 443]);
from(s, 'i',   [180 487 220 503]);
from(s, 'T_k', [180 517 220 533]);
goto(s, 'i',   [90 140 130 156]);
goto(s, 'T_k', [90 390 130 406]);

blk(s, 'simulink/Math Operations/Sum', 'v_cell sum', [580 200 610 300], 'Inputs', '+---', 'IconShape', 'rectangular');
out(s, 'v_cell', 1, [670 243 700 257]);
out(s, 'ocv',    2, [670 183 700 197]);
out(s, 'soc',    3, [670 63 700 77]);

ln(s, 'i_cell/1', 'dSOC gain/1');
ln(s, 'i_cell/1', 'goto i/1');
ln(s, 'T_core/1', 'goto T_k/1');
ln(s, 'dSOC gain/1', 'SOC state/1', 'dsoc');
ln(s, 'dSOC gain/1', 'x Ts/1');
ln(s, 'SOC state/1', 'SOC next/1', 'soc_k');
ln(s, 'SOC state/1', 'goto soc_k/1');
ln(s, 'x Ts/1', 'SOC next/2');
ln(s, 'SOC next/1', 'soc/1', 'soc_next');
ln(s, 'from soc_k/1', 'OCV(SOC)/1');
ln(s, 'from soc_k1/1', 'Mux/1');
ln(s, 'from T_k/1', 'Mux/2');
ln(s, 'Mux/1', 'R0(SOC,T)/1');
ln(s, 'R0(SOC,T)/1', 'R0 drop/1', 'r0');
ln(s, 'from i/1', 'R0 drop/2');
ln(s, 'from i1/1', 'RC1 (fast)/1');
ln(s, 'from T_k1/1', 'RC1 (fast)/2');
ln(s, 'from i2/1', 'RC2 (slow)/1');
ln(s, 'from T_k2/1', 'RC2 (slow)/2');
ln(s, 'OCV(SOC)/1', 'v_cell sum/1', 'ocv');
ln(s, 'R0 drop/1', 'v_cell sum/2', 'v_r0');
ln(s, 'RC1 (fast)/1', 'v_cell sum/3', 'v1');
ln(s, 'RC2 (slow)/1', 'v_cell sum/4', 'v2');
ln(s, 'v_cell sum/1', 'v_cell/1', 'v_cell');
ln(s, 'OCV(SOC)/1', 'ocv/1');
note(s, ['v_cell = OCV(SOC) - R0*i - v1 - v2' newline ...
    'SOC[k+1] = SOC[k] - i*Ts/(3600*Q)  (Forward Euler)' newline ...
    'OCV and R0 use SOC[k]; the reported SOC is SOC[k+1].' newline ...
    'Tags: [i] cell current, [T_k] core temperature, [soc_k] SOC at step start.'], [90 590], 470);
mask(s, {'kR', 'Resistance scale', kR; 'kQ', 'Capacity scale', kQ; 'kT', 'RC time-constant scale', kT}, ...
    'Cell model: SOC, OCV, R0, two RC branches');
end

%% ---- RC dalı: v[k] = a*v[k-1] + b*i,  a = exp(-Ts/(R C)), b = R(1-a) ----
function rc_sub(parent, name, pos, r, c, ea)
s = sub(parent, name, pos, 'lightBlue');
clear_sub(s);
in(s, 'i_cell', 1, [30 123 60 137]);
in(s, 'T_core', 2, [30 63 60 77]);
fT = 'exp(ea/P.Rgas*(1/(u+273.15)-1/298.15))';
blk(s, 'simulink/User-Defined Functions/Fcn', 'a(T)', [110 40 230 70], 'Expr', ['exp(-P.Ts/(kT*r*' fT '*c))']);
blk(s, 'simulink/User-Defined Functions/Fcn', 'b(T)', [110 100 230 130], ...
    'Expr', ['kR*r*' fT '*(1-exp(-P.Ts/(kT*r*' fT '*c)))']);
blk(s, 'simulink/Math Operations/Product', 'b*i', [300 90 330 140]);
blk(s, 'simulink/Math Operations/Product', 'a*v', [300 180 330 230]);
blk(s, 'simulink/Math Operations/Sum', 'Sum', [380 130 400 150], 'Inputs', '++', 'IconShape', 'round');
blk(s, 'simulink/Discrete/Unit Delay', 'v[k-1]', [420 255 460 285], ...
    'InitialCondition', '0', 'SampleTime', 'P.Ts', 'Orientation', 'left');
out(s, 'v', 1, [520 133 550 147]);
ln(s, 'T_core/1', 'a(T)/1');
ln(s, 'T_core/1', 'b(T)/1');
ln(s, 'b(T)/1', 'b*i/1', 'b');
ln(s, 'i_cell/1', 'b*i/2');
ln(s, 'b*i/1', 'Sum/1');
ln(s, 'a*v/1', 'Sum/2');
ln(s, 'Sum/1', 'v/1', 'v');
ln(s, 'Sum/1', 'v[k-1]/1');
ln(s, 'a(T)/1', 'a*v/1', 'a');
ln(s, 'v[k-1]/1', 'a*v/2', 'v_prev');
note(s, ['RC branch, exact (ZOH) discretization:' newline ...
    'v[k] = a*v[k-1] + b*i[k]' newline ...
    'a = exp(-Ts/(R*C)),  b = R*(1-a),  R = R(T) (Arrhenius)' newline ...
    'Weak group: b uses the larger R, a keeps the normal time constant.' newline ...
    'Unit Delay = "value of the previous step" (breaks the loop).'], [40 310], 420);
mask(s, {'r', 'R at 25 C [ohm]', r; 'c', 'C [F]', c; 'ea', 'Activation energy [J/mol]', ea; ...
    'kR', 'Resistance scale', 'kR'; 'kT', 'Time-constant scale', 'kT'}, 'RC branch');
end

%% ---- Termal: çekirdek + yüzey düğümü (açık Euler) ----
function thermal_sub(parent, name, pos)
% Düğümler arası geri beslemeler ([Tc_k], [Ts_k], [q_sc]) Goto/From ile
s = sub(parent, name, pos, 'lightBlue');
clear_sub(s);
in(s, 'i_cell',    1, [30 43 60 57]);
in(s, 'ocv',       2, [30 83 60 97]);
in(s, 'v_cell',    3, [30 123 60 137]);
in(s, 'T_amb',     4, [30 313 60 327]);
in(s, 'Ru_factor', 5, [30 383 60 397]);

area(s, 'Heat generation (Bernardi)', [90 20 330 160], 'lightBlue');
blk(s, 'simulink/Math Operations/Sum', 'ocv - v', [120 85 140 135], 'Inputs', '+-', 'IconShape', 'rectangular');
blk(s, 'simulink/Math Operations/Product', 'q', [200 45 230 105]);

area(s, 'Core node', [370 20 820 160], 'lightBlue');
blk(s, 'simulink/Math Operations/Sum', 'core in', [430 60 450 100], 'Inputs', '++', 'IconShape', 'rectangular');
from(s, 'q_sc', [380 87 420 103]);
blk(s, 'simulink/Math Operations/Gain', 'Core capacity', [480 65 530 95], 'Gain', '1/P.cc');
blk(s, 'simulink/Discrete/Discrete-Time Integrator', 'Tc state', [570 60 630 100], ...
    'IntegratorMethod', 'Integration: Forward Euler', 'InitialCondition', 'T_amb', 'SampleTime', 'P.Ts');
blk(s, 'simulink/Math Operations/Gain', 'xTs c', [570 115 610 135], 'Gain', 'P.Ts');
blk(s, 'simulink/Math Operations/Sum', 'Tc next', [700 70 720 100], 'Inputs', '++', 'IconShape', 'round');
goto(s, 'Tc_k', [700 125 750 141]);

area(s, 'Core-surface conduction', [370 180 820 270], 'lightBlue');
from(s, 'Ts_k', [380 202 420 218]);
from(s, 'Tc_k', [380 227 420 243]);
blk(s, 'simulink/Math Operations/Sum', 'Ts - Tc', [440 205 460 245], 'Inputs', '+-', 'IconShape', 'rectangular');
blk(s, 'simulink/Math Operations/Gain', 'Core-surface', [490 210 540 240], 'Gain', '1/P.rc');
goto(s, 'q_sc', [580 217 630 233]);

area(s, 'Surface node', [90 290 820 450], 'lightBlue');
from(s, 'Ts_k', [110 337 150 353]);
blk(s, 'simulink/Math Operations/Gain', 'ru', [110 380 160 410], 'Gain', 'P.ru');
blk(s, 'simulink/Math Operations/Sum', 'Tamb - Ts', [190 305 210 345], 'Inputs', '+-', 'IconShape', 'rectangular');
blk(s, 'simulink/Math Operations/Divide', 'q_amb', [250 310 280 360]);
blk(s, 'simulink/Math Operations/Sum', 'surf in', [430 315 450 365], 'Inputs', '+-', 'IconShape', 'rectangular');
from(s, 'q_sc', [370 352 410 368]);
blk(s, 'simulink/Math Operations/Gain', 'Surface capacity', [480 325 530 355], 'Gain', '1/P.cs');
blk(s, 'simulink/Discrete/Discrete-Time Integrator', 'Ts state', [570 320 630 360], ...
    'IntegratorMethod', 'Integration: Forward Euler', 'InitialCondition', 'T_amb', 'SampleTime', 'P.Ts');
blk(s, 'simulink/Math Operations/Gain', 'xTs s', [570 380 610 400], 'Gain', 'P.Ts');
blk(s, 'simulink/Math Operations/Sum', 'Ts next', [700 330 720 360], 'Inputs', '++', 'IconShape', 'round');
goto(s, 'Ts_k', [700 395 750 411]);

out(s, 'T_core', 1, [870 78 900 92]);
out(s, 'T_surf', 2, [870 338 900 352]);
out(s, 'T_core_k', 3, [870 158 900 172]);

ln(s, 'ocv/1', 'ocv - v/1');
ln(s, 'v_cell/1', 'ocv - v/2');
ln(s, 'i_cell/1', 'q/1');
ln(s, 'ocv - v/1', 'q/2');
ln(s, 'q/1', 'core in/1', 'q');
ln(s, 'from q_sc/1', 'core in/2');
ln(s, 'core in/1', 'Core capacity/1');
ln2(s, 'Core capacity/1', 'xTs c/1');
ln(s, 'Core capacity/1', 'Tc state/1');
ln(s, 'Tc state/1', 'Tc next/1', 'Tc_k');
ln(s, 'Tc state/1', 'goto Tc_k/1');
ln(s, 'Tc state/1', 'T_core_k/1');
ln(s, 'xTs c/1', 'Tc next/2');
ln(s, 'Tc next/1', 'T_core/1', 'T_core');
ln(s, 'from Ts_k/1', 'Ts - Tc/1');
ln(s, 'from Tc_k/1', 'Ts - Tc/2');
ln(s, 'Ts - Tc/1', 'Core-surface/1');
ln(s, 'Core-surface/1', 'goto q_sc/1', 'q_sc');
ln(s, 'T_amb/1', 'Tamb - Ts/1');
ln(s, 'from Ts_k1/1', 'Tamb - Ts/2');
ln(s, 'Ru_factor/1', 'ru/1');
ln(s, 'Tamb - Ts/1', 'q_amb/1');
ln(s, 'ru/1', 'q_amb/2', 'ru_eff');
ln(s, 'q_amb/1', 'surf in/1', 'q_amb');
ln(s, 'from q_sc1/1', 'surf in/2');
ln(s, 'surf in/1', 'Surface capacity/1');
ln2(s, 'Surface capacity/1', 'xTs s/1');
ln(s, 'Surface capacity/1', 'Ts state/1');
ln(s, 'Ts state/1', 'Ts next/1', 'Ts_k');
ln(s, 'Ts state/1', 'goto Ts_k/1');
ln(s, 'xTs s/1', 'Ts next/2');
ln(s, 'Ts next/1', 'T_surf/1', 'T_surf');
note(s, ['Heat q = i*(OCV - v)  ->  core (C_c)  <-R_c->  surface (C_s)  <-R_u*factor->  ambient' newline ...
    'Ru_factor > 1 = cooling fault (fan/pump failure).' newline ...
    'T_core_k (state at step start) goes back to the cells; T_core / T_surf are the updated values.' newline ...
    'Tags: [Tc_k], [Ts_k] node temperatures at step start, [q_sc] heat flow surface -> core.'], ...
    [90 470], 730);
end

%% ---- Seri dizi: 19 grup, biri zayıf olabilir ----
function string_sub(parent, name, pos)
s = sub(parent, name, pos, 'lightBlue');
clear_sub(s);
in(s, 'v_cell',   1, [30 63 60 77]);
in(s, 'v_weak',   2, [30 143 60 157]);
in(s, 'soc',      3, [30 343 60 357]);
in(s, 'soc_weak', 4, [30 393 60 407]);
blk(s, 'simulink/Sources/Constant', 'Weak_on', [60 440 110 465], 'Value', 'Weak_on', 'SampleTime', 'P.Ts');
blk(s, 'simulink/Math Operations/Gain', 'Ns', [120 40 170 70], 'Gain', 'P.Ns');
blk(s, 'simulink/Math Operations/Gain', 'Ns-1', [120 90 170 120], 'Gain', 'P.Ns-1');
blk(s, 'simulink/Math Operations/Sum', 'Sum weak', [210 95 230 125], 'Inputs', '++', 'IconShape', 'round');
blk(s, 'simulink/Math Operations/MinMax', 'min', [200 170 230 200], 'Function', 'min', 'Inputs', '2');
blk(s, 'simulink/Math Operations/MinMax', 'max', [200 240 230 270], 'Function', 'max', 'Inputs', '2');
sw(s, 'V_pack sel',  [300 40 340 120]);
sw(s, 'Vmin sel',    [300 160 340 210]);
sw(s, 'Vmax sel',    [300 230 340 280]);
sw(s, 'SOC_w sel',   [300 340 340 410]);
out(s, 'V_pack',     1, [400 73 430 87]);
out(s, 'V_cell_min', 2, [400 178 430 192]);
out(s, 'V_cell_max', 3, [400 248 430 262]);
out(s, 'SOC_weak',   4, [400 368 430 382]);
ln(s, 'v_cell/1', 'Ns/1');
ln(s, 'v_cell/1', 'Ns-1/1');
ln(s, 'Ns-1/1', 'Sum weak/1');
ln(s, 'v_weak/1', 'Sum weak/2');
ln(s, 'Sum weak/1', 'V_pack sel/1');
ln(s, 'Weak_on/1', 'V_pack sel/2', 'weak_on');
ln(s, 'Ns/1', 'V_pack sel/3');
ln(s, 'v_cell/1', 'min/1');  ln(s, 'v_weak/1', 'min/2');
ln(s, 'v_cell/1', 'max/1');  ln(s, 'v_weak/1', 'max/2');
ln(s, 'min/1', 'Vmin sel/1');  ln(s, 'Weak_on/1', 'Vmin sel/2');  ln(s, 'v_cell/1', 'Vmin sel/3');
ln(s, 'max/1', 'Vmax sel/1');  ln(s, 'Weak_on/1', 'Vmax sel/2');  ln(s, 'v_cell/1', 'Vmax sel/3');
ln(s, 'soc_weak/1', 'SOC_w sel/1');  ln(s, 'Weak_on/1', 'SOC_w sel/2');  ln(s, 'soc/1', 'SOC_w sel/3');
ln(s, 'V_pack sel/1', 'V_pack/1', 'V_pack');
ln(s, 'Vmin sel/1', 'V_cell_min/1', 'V_cell_min');
ln(s, 'Vmax sel/1', 'V_cell_max/1', 'V_cell_max');
ln(s, 'SOC_w sel/1', 'SOC_weak/1', 'SOC_weak');
note(s, ['19 series groups (12 cells in parallel each).' newline ...
    'Weak_on = 0: V_pack = 19*v_cell.' newline ...
    'Weak_on = 1: V_pack = 18*v_cell + v_weak; V_min/V_max see the weak group.'], [30 490], 400);
end

%% ===================== Sensors - CAN =====================
function build_sensors(s)
clear_sub(s);
rows = struct('n', {'V_pack', 'I_pack', 'T_surf', 'V_cell_min', 'V_cell_max'}, ...
              'port', {2, 1, 3, 4, 5}, 'y', {60, 150, 280, 370, 450}, ...
              'sig', {'sig_v', 'sig_i', 'sig_t', 'sig_vc', 'sig_vc'}, ...
              'seed', {'seed_v', 'seed_i', 'seed_t', 'seed_vmin', 'seed_vmax'}, ...
              'lsb', {'lsb_v', 'lsb_i', 'lsb_t', 'lsb_vc', 'lsb_vc'}, ...
              'q', {'V_q', 'I_q', 'T_q', 'Vmin_q', 'Vmax_q'});
area(s, 'Sensor errors (noise + offset)', [90 20 300 530], 'gray');
area(s, 'Fault injection', [320 20 520 330], 'gray');
area(s, 'CAN 0x101 / 0x102 resolution', [560 20 760 530], 'gray');
for r = rows
    y = r.y;
    in(s, r.n, r.port, [30 y+3 60 y+17]);
    blk(s, 'simulink/Sources/Random Number', ['noise ' r.n], [110 y+30 160 y+55], ...
        'Mean', '0', 'Variance', [r.sig '^2'], 'Seed', r.seed, 'SampleTime', 'P.Ts');
    blk(s, 'simulink/Discontinuities/Quantizer', ['q ' r.n], [600 y 660 y+20], ...
        'QuantizationInterval', r.lsb);
end
blk(s, 'simulink/Sources/Constant', 'offset I', [110 230 160 248], 'Value', 'bias_i', 'SampleTime', 'P.Ts');
blk(s, 'simulink/Math Operations/Sum', '+V',    [220 55 240 85],   'Inputs', '++', 'IconShape', 'rectangular');
blk(s, 'simulink/Math Operations/Sum', '+I',    [220 145 240 175], 'Inputs', '+++', 'IconShape', 'rectangular');
blk(s, 'simulink/Math Operations/Sum', '+T',    [220 275 240 305], 'Inputs', '++', 'IconShape', 'rectangular');
blk(s, 'simulink/Math Operations/Sum', '+Vmin', [220 365 240 395], 'Inputs', '++', 'IconShape', 'rectangular');
blk(s, 'simulink/Math Operations/Sum', '+Vmax', [220 445 240 475], 'Inputs', '++', 'IconShape', 'rectangular');
blk(s, 'simulink/Sources/Constant', 'Fault_mode', [340 230 400 250], 'Value', 'Fault_mode', 'SampleTime', 'P.Ts');
blk(s, 'simulink/Sources/Constant', 'Fault_t',    [340 275 400 295], 'Value', 'Fault_t', 'SampleTime', 'P.Ts');
mfn(s, 'Fault injector', [420 50 500 310], ...
    'function [V_out, I_out, T_out] = fault_blk(V_in, I_in, T_in, Fault_mode, Fault_t)', ...
    '[V_out, I_out, T_out] = fault_injector(V_in, I_in, T_in, Fault_mode, Fault_t);');
set_param([s '/Fault injector'], 'BackgroundColor', 'gray');
blk(s, 'simulink/Signal Routing/Bus Creator', 'CAN frames', [820 40 825 520], 'Inputs', '5');
out(s, 'can', 1, [880 243 910 257]);

ln(s, 'V_pack/1', '+V/1');   ln(s, 'noise V_pack/1', '+V/2');
ln(s, 'I_pack/1', '+I/1');   ln(s, 'offset I/1', '+I/2');   ln(s, 'noise I_pack/1', '+I/3');
ln(s, 'T_surf/1', '+T/1');   ln(s, 'noise T_surf/1', '+T/2');
ln(s, 'V_cell_min/1', '+Vmin/1');  ln(s, 'noise V_cell_min/1', '+Vmin/2');
ln(s, 'V_cell_max/1', '+Vmax/1');  ln(s, 'noise V_cell_max/1', '+Vmax/2');
ln(s, '+V/1', 'Fault injector/1', 'V_sens');
ln(s, '+I/1', 'Fault injector/2', 'I_sens');
ln(s, '+T/1', 'Fault injector/3', 'T_sens');
ln(s, 'Fault_mode/1', 'Fault injector/4');
ln(s, 'Fault_t/1', 'Fault injector/5');
ln(s, 'Fault injector/1', 'q V_pack/1');
ln(s, 'Fault injector/2', 'q I_pack/1');
ln(s, 'Fault injector/3', 'q T_surf/1');
ln(s, '+Vmin/1', 'q V_cell_min/1', 'Vmin_sens');
ln(s, '+Vmax/1', 'q V_cell_max/1', 'Vmax_sens');
for k = 1:5
    ln(s, ['q ' rows(k).n '/1'], sprintf('CAN frames/%d', k), rows(k).q);
end
ln(s, 'CAN frames/1', 'can/1', 'can');
note(s, ['What the EMU board measures and sends to the ECU over CAN (10 Hz):' newline ...
    '0x101 = V_pack, I_pack, T_surf (0.1 V / 0.1 A / 0.1 C),  0x102 = V_min, V_max (1 mV).' newline ...
    'Each signal: truth + Gaussian noise (+ current offset), then rounded to the CAN LSB.' newline ...
    'Fault_mode 1..5 = voltage spike, frozen current, open NTC, frozen T, current offset.'], [90 560], 670);
end

%% ===================== BMS =====================
function build_bms(s)
clear_sub(s);
in(s, 'can',   1, [30 103 60 117]);
in(s, 'T_amb', 2, [30 233 60 247]);
blk(s, 'simulink/Signal Routing/Bus Selector', 'CAN sel', [110 60 115 160], ...
    'OutputSignals', 'V_q,I_q,T_q,Vmin_q,Vmax_q');
ln(s, 'can/1', 'CAN sel/1', 'can');
goto(s, 'T_amb', [100 230 160 250]);
ln(s, 'T_amb/1', 'goto T_amb/1');

% 1) CAN alımı
area(s, '1  CAN reception: CRC, alive counter, timeout', [90 20 760 220], 'green');
cst(s, {'Can_mode', 'Can_msg', 'Can_t', 'Can_dur'}, 160, 210);
mfn(s, 'CAN Rx', [330 40 470 210], ...
    'function [V, I, T, V_min, V_max, CAN_ok, can_fault] = canrx_blk(V_in, I_in, T_in, Vmin_in, Vmax_in, Can_mode, Can_msg, Can_t, Can_dur)', ...
    '[V, I, T, V_min, V_max, CAN_ok, can_fault] = can_rx(V_in, I_in, T_in, Vmin_in, Vmax_in, Can_mode, Can_msg, Can_t, Can_dur);');
for k = 1:5, ln(s, sprintf('CAN sel/%d', k), sprintf('CAN Rx/%d', k)); end
for k = 1:4, ln(s, sprintf('c%d/1', k), sprintf('CAN Rx/%d', 5 + k)); end
blk(s, 'simulink/Signal Routing/Bus Creator', 'meas', [560 40 565 200], 'Inputs', '6');
mnames = {'V', 'I', 'T', 'V_min', 'V_max', 'CAN_ok'};
for k = 1:6, ln(s, sprintf('CAN Rx/%d', k), sprintf('meas/%d', k), mnames{k}); end
blk(s, 'simulink/Sinks/Terminator', 'can_fault', [520 200 535 215]);
ln(s, 'CAN Rx/7', 'can_fault/1', 'can_fault');
goto(s, 'meas', [620 110 680 130]);
ln(s, 'meas/1', 'goto meas/1', 'meas');

% 2) Sensör teşhisi
area(s, '2  Sensor diagnostics (plausibility)', [90 250 760 380], 'green');
from(s, 'meas', [110 290 160 310]);
sel(s, 'sel2', [190 280 195 320], 'I,T');
blk(s, 'simulink/Sources/Constant', 'Diag_on', [190 340 240 360], 'Value', 'Diag_on', 'SampleTime', 'P.Ts');
mfn(s, 'Sensor diag', [330 280 470 360], ...
    'function [T_valid, I_valid] = diag_blk(I_meas, T_meas, Diag_on)', ...
    '[T_valid, I_valid] = sensor_diag(I_meas, T_meas, Diag_on);');
ln(s, 'from meas/1', 'sel2/1');
ln(s, 'sel2/1', 'Sensor diag/1');  ln(s, 'sel2/2', 'Sensor diag/2');  ln(s, 'Diag_on/1', 'Sensor diag/3');
goto(s, 'T_valid', [620 285 680 305]);  ln(s, 'Sensor diag/1', 'goto T_valid/1', 'T_valid');
goto(s, 'I_valid', [620 335 680 355]);  ln(s, 'Sensor diag/2', 'goto I_valid/1', 'I_valid');

% 3) SOC kestirimi (EKF)
area(s, '3  SOC estimation: Extended Kalman Filter', [90 410 760 600], 'green');
from(s, 'meas', [110 440 160 460]);
sel(s, 'sel3', [190 430 195 480], 'I,V,T');
from(s, 'T_valid', [190 495 250 515]);
from(s, 'Ts_prev', [190 520 250 540]);
blk(s, 'simulink/Sources/Constant', 'Gate_on', [190 545 240 560], 'Value', 'Diag_on', 'SampleTime', 'P.Ts');
blk(s, 'simulink/Sources/Constant', 'Bms_Q', [270 545 310 560], 'Value', 'Bms_Q', 'SampleTime', 'P.Ts');
blk(s, 'simulink/Sources/Constant', 'Bms_R', [270 565 310 580], 'Value', 'Bms_R', 'SampleTime', 'P.Ts');
blk(s, 'simulink/Sources/Constant', 'Dec_on', [190 570 240 585], 'Value', 'Dec_on', 'SampleTime', 'P.Ts');
mfn(s, 'EKF', [330 430 470 590], ...
    'function [SOC_est, bias_est, innov, rejected, k_R] = ekf_blk(I_meas, V_meas, T_meas, T_valid, Ts_hat_prev, Gate_on, Q_scale, R_scale, Zero_on)', ...
    '[SOC_est, bias_est, innov, rejected, k_R] = ekf_soc(I_meas, V_meas, T_meas, T_valid, Ts_hat_prev, Gate_on, Q_scale, R_scale, Zero_on);');
ln(s, 'from meas1/1', 'sel3/1');
ln(s, 'sel3/1', 'EKF/1');  ln(s, 'sel3/2', 'EKF/2');  ln(s, 'sel3/3', 'EKF/3');
ln(s, 'from T_valid/1', 'EKF/4');  ln(s, 'from Ts_prev/1', 'EKF/5');
ln(s, 'Gate_on/1', 'EKF/6');  ln(s, 'Bms_Q/1', 'EKF/7');  ln(s, 'Bms_R/1', 'EKF/8');  ln(s, 'Dec_on/1', 'EKF/9');
eknames = {'SOC_est', 'bias_est', 'innov', 'rejected', 'k_R'};
for k = 1:5
    goto(s, eknames{k}, [620 425 + 30*k 680 445 + 30*k]);
    ln(s, sprintf('EKF/%d', k), ['goto ' eknames{k} '/1'], eknames{k});
end

% 4) Çekirdek sıcaklığı gözlemcisi
area(s, '4  Core temperature observer + thermal anomaly', [90 630 760 830], 'green');
from(s, 'meas', [110 660 160 680]);
sel(s, 'sel4', [190 650 195 700], 'I,V,T');
from(s, 'SOC_est', [190 710 250 730]);
from(s, 'T_amb', [190 740 250 760]);
from(s, 'T_valid', [190 770 250 790]);
mfn(s, 'Thermal observer', [330 650 470 790], ...
    'function [Tc_hat, Ts_hat, Ru_hat, T_anom] = thobs_blk(I_meas, V_meas, SOC_est, T_meas, T_amb, T_valid)', ...
    '[Tc_hat, Ts_hat, Ru_hat, T_anom] = thermal_observer(I_meas, V_meas, SOC_est, T_meas, T_amb, T_valid);');
ln(s, 'from meas2/1', 'sel4/1');
ln(s, 'sel4/1', 'Thermal observer/1');  ln(s, 'sel4/2', 'Thermal observer/2');
ln(s, 'from SOC_est/1', 'Thermal observer/3');  ln(s, 'sel4/3', 'Thermal observer/4');
ln(s, 'from T_amb/1', 'Thermal observer/5');  ln(s, 'from T_valid1/1', 'Thermal observer/6');
thnames = {'Tc_hat', 'Ts_hat', 'Ru_hat', 'T_anom'};
for k = 1:4
    goto(s, thnames{k}, [620 640 + 30*k 680 660 + 30*k]);
    ln(s, sprintf('Thermal observer/%d', k), ['goto ' thnames{k} '/1'], thnames{k});
end
blk(s, 'simulink/Discrete/Unit Delay', 'Ts_hat[k-1]', [520 795 560 820], ...
    'InitialCondition', 'T_amb', 'SampleTime', 'P.Ts');
ln(s, 'Thermal observer/2', 'Ts_hat[k-1]/1');
goto(s, 'Ts_prev', [620 798 680 818]);
ln(s, 'Ts_hat[k-1]/1', 'goto Ts_prev/1', 'Ts_hat_prev');

% 5) Sağlık: iç direnç + SOH
area(s, '5  Health: online internal resistance + SOH', [800 20 1400 220], 'green');
from(s, 'meas', [820 50 870 70]);
sel(s, 'sel5', [890 40 895 80], 'I,V');
from(s, 'Tc_hat', [820 90 880 110]);
from(s, 'SOC_est', [820 115 880 135]);
from(s, 'I_valid', [820 140 880 160]);
blk(s, 'simulink/Sources/Constant', 'Rint_num0', [820 165 880 180], 'Value', 'Rint_num0', 'SampleTime', 'P.Ts');
blk(s, 'simulink/Sources/Constant', 'Rint_den0', [820 185 880 200], 'Value', 'Rint_den0', 'SampleTime', 'P.Ts');
mfn(s, 'R_int estimator', [960 40 1080 210], ...
    'function [rr_hat, num, den, n_ev] = rint_blk(I_meas, V_meas, Tc_hat, SOC_est, I_valid, num0, den0)', ...
    '[rr_hat, num, den, n_ev] = rint_estimator(I_meas, V_meas, Tc_hat, SOC_est, I_valid, num0, den0);');
ln(s, 'from meas3/1', 'sel5/1');
ln(s, 'sel5/1', 'R_int estimator/1');  ln(s, 'sel5/2', 'R_int estimator/2');
ln(s, 'from Tc_hat/1', 'R_int estimator/3');  ln(s, 'from SOC_est1/1', 'R_int estimator/4');
ln(s, 'from I_valid/1', 'R_int estimator/5');
ln(s, 'Rint_num0/1', 'R_int estimator/6');  ln(s, 'Rint_den0/1', 'R_int estimator/7');
blk(s, 'simulink/Sources/Constant', 'Usage', [1120 50 1170 70], 'Value', 'Usage', 'SampleTime', 'P.Ts');
mfn(s, 'SOH (ML tree)', [1220 50 1320 110], ...
    'function SOH_hat = soh_blk(Usage, rr_hat)', ...
    'SOH_hat = soh_tree(Usage(1), Usage(2), Usage(3), Usage(4), Usage(5), rr_hat);');
ln(s, 'Usage/1', 'SOH (ML tree)/1');
ln(s, 'R_int estimator/1', 'SOH (ML tree)/2', 'rr_hat');
blk(s, 'simulink/Sinks/Terminator', 'SOH_hat', [1350 75 1365 90]);
ln(s, 'SOH (ML tree)/1', 'SOH_hat/1', 'SOH_hat');
for k = 2:4
    blk(s, 'simulink/Sinks/Terminator', sprintf('rint%d', k), [1120 110 + 30*k 1135 125 + 30*k]);
    ln(s, sprintf('R_int estimator/%d', k), sprintf('rint%d/1', k));
end

% 6) Karar
area(s, '6  Decision: NORMAL / DERATE / LIMP / SAFE + allowed current', [800 250 1400 800], 'green');
from(s, 'meas', [820 280 870 300]);
sel(s, 'sel6', [890 270 895 350], 'I,V_min,V_max,CAN_ok,T');
dec_in = {'sel6/1', 'sel6/2', 'sel6/3', 'Tc_hat', 'Ts_hat', 'Ru_hat', 'SOC_est', 'bias_est', ...
          'T_valid', 'I_valid', 'sel6/4', 'sel6/5', 'T_amb', 'Dec_on', 'I_allow_dis', ...
          'I_allow_chg', 'T_anom', 'k_R'};
mfn(s, 'Decision', [1080 280 1220 780], ...
    ['function [state, I_allow_dis, I_allow_chg, psi, cause, psi_s, dom, want, hard] = dec_blk(I_meas, V_min, V_max, ' ...
     'Tc_hat, Ts_hat, Ru_hat, SOC_est, bias_est, T_valid, I_valid, CAN_ok, T_meas, T_amb, Dec_on, ' ...
     'I_fix_dis, I_fix_chg, T_anom, k_R)'], ...
    sprintf(['if Dec_on > 0.5\n' ...
     '    [state, I_allow_dis, I_allow_chg, psi, cause, psi_s, dom, ~, ~, ~, want, hard] = decision_core(I_meas, V_min, V_max, ' ...
     'Tc_hat, Ts_hat, Ru_hat, SOC_est, bias_est, T_valid, I_valid, CAN_ok, T_meas, T_amb, T_anom, k_R);\n' ...
     'else\n' ...
     '    %% Dec_on = 0: fixed datasheet limits (old open-loop tests)\n' ...
     '    state = 1; I_allow_dis = I_fix_dis; I_allow_chg = I_fix_chg; psi = 0; cause = 0; psi_s = 0; dom = 0; want = 1; hard = 0;\n' ...
     'end']));
ln(s, 'from meas4/1', 'sel6/1');
for k = 1:18
    y = 280 + 500 * (k - 0.5) / 18;
    src = dec_in{k};
    if any(src == '/')
        ln(s, src, sprintf('Decision/%d', k));
    elseif any(strcmp(src, {'Dec_on', 'I_allow_dis', 'I_allow_chg'}))
        blk(s, 'simulink/Sources/Constant', [src ' c'], [960 y-8 1030 y+8], 'Value', src, 'SampleTime', 'P.Ts');
        ln(s, [src ' c/1'], sprintf('Decision/%d', k));
    else
        nm = from(s, src, [960 y-8 1030 y+8]);
        ln(s, [nm '/1'], sprintf('Decision/%d', k));
    end
end
blk(s, 'simulink/Signal Routing/Mux', 'I_allow mux', [1280 300 1285 360], 'Inputs', '2');
ln(s, 'Decision/2', 'I_allow mux/1', 'I_allow_dis');
ln(s, 'Decision/3', 'I_allow mux/2', 'I_allow_chg');
nm = {'', '', '', 'psi', 'cause', 'psi_s', 'dom'};
for k = 4:7
    blk(s, 'simulink/Sinks/Terminator', ['t_' nm{k}], [1280 380 + 40*k 1295 395 + 40*k]);
    ln(s, sprintf('Decision/%d', k), ['t_' nm{k} '/1'], nm{k});
end

% Çıkışlar
out(s, 'I_allow', 1, [1460 323 1490 337]);
out(s, 'state',   2, [1460 433 1490 447]);
out(s, 'est',     3, [1460 553 1490 567]);
ln(s, 'I_allow mux/1', 'I_allow/1', 'I_allow');
chart_sub(s, 'Operating mode', [1280 620 1400 700]);
ln(s, 'Decision/8', 'Operating mode/1', 'want');
ln(s, 'Decision/9', 'Operating mode/2', 'hard');
ln(s, 'Operating mode/1', 'state/1', 'state');
blk(s, 'simulink/Sinks/Terminator', 't_state_logic', [1280 400 1295 415]);
ln(s, 'Decision/1', 't_state_logic/1', 'state_logic');
n1 = from(s, 'SOC_est', [1300 530 1360 550]);
n2 = from(s, 'Tc_hat', [1300 570 1360 590]);
blk(s, 'simulink/Signal Routing/Bus Creator', 'est bus', [1400 520 1405 600], 'Inputs', '2');
ln(s, [n1 '/1'], 'est bus/1', 'SOC_est');
ln(s, [n2 '/1'], 'est bus/2', 'Tc_hat');
ln(s, 'est bus/1', 'est/1', 'est');

note(s, ['ECU SOFTWARE. Each green block calls the same .m file that was ported to C on the STM32' newline ...
    '(simulink/*.m  <->  bms_ecu/bms/common/bms_algo.c, bms_can.c).' newline ...
    'Goto/From tags ([meas], [SOC_est], ...) carry signals between the numbered steps 1-6.' newline ...
    'Order per 0.1 s step: CAN Rx -> diagnostics -> EKF -> thermal observer -> health -> decision.' newline ...
    'Dec_on = 0: fixed limits (open loop); Dec_on = 1: the decision limits the current (closed loop).' newline ...
    'Step 6 is split: the MATLAB Function computes the stress index, limits and the requested mode' newline ...
    '(want, hard); the Stateflow chart "Operating mode" owns the state transitions (open it while simulating).'], ...
    [90 850], 760);

% Loglanacak BMS sinyalleri
logp(s, 'EKF', 1);  logp(s, 'EKF', 2);  logp(s, 'EKF', 5);
logp(s, 'Thermal observer', 1);  logp(s, 'Thermal observer', 3);  logp(s, 'Thermal observer', 4);
logp(s, 'Sensor diag', 1);  logp(s, 'Sensor diag', 2);
logp(s, 'CAN Rx', 6);  logp(s, 'R_int estimator', 1);
for k = 1:5, logp(s, 'Decision', k); end
logp(s, 'Operating mode', 1);
for k = 1:3, logp(s, 'CAN Rx', k); end
end

%% ---- Stateflow: çalışma modu durum makinesi ----
function chart_sub(s, name, pos)
% decision_logic.m'deki "durum + histerezis" bölümünün birebir karşılığı:
%   sert sınır (hard) -> SAFE (kilitli); kısıtlayıcı yön anında; gevşetici yön
%   want < durum iken art arda N adım (10 s) bekler. test_chart_vectors bunu doğrular.
P = bms_param_struct();
n_der  = round(P.dec_t_exit_derate / P.Ts);
n_limp = round(P.dec_t_exit_limp / P.Ts);
add_block('sflib/Chart', [s '/' name], 'Position', pos);
ch = find(sfroot, '-isa', 'Stateflow.Chart', 'Path', [s '/' name]);
ch.ActionLanguage = 'MATLAB';
ch.ChartUpdate = 'INHERITED';
ch.ExecuteAtInitialization = true;   % ilk adımda da geçişler değerlendirilir (decision_logic gibi)
% geçiş öncelikleri ExecutionOrder ile açıkça verilir (tr)
dat(ch, 'want', 'Input', '');
dat(ch, 'hard', 'Input', '');
dat(ch, 'state', 'Output', '');
dat(ch, 'n_ok', 'Local', '0');
dat(ch, 'N_DER', 'Constant', num2str(n_der));
dat(ch, 'N_LIMP', 'Constant', num2str(n_limp));

relax = sprintf('du:\nif want < %%d\n    n_ok = n_ok + 1;\nelse\n    n_ok = 0;\nend');
% Yerleşim: soldan sağa giderek kısıtlayıcı; üst oklar = sıkılaşma (anında),
% alt oklar = gevşeme (10 s), aşağı oklar = SAFE (kilitli)
sN = st(ch, sprintf('NORMAL\nen: state = 1; n_ok = 0;\ndu: n_ok = 0;'), [40 150 190 100]);
sD = st(ch, sprintf(['DERATE\nen: state = 2; n_ok = 0;\n' relax], 2), [380 150 190 130]);
sL = st(ch, sprintf(['LIMP\nen: state = 3; n_ok = 0;\n' relax], 3), [720 150 190 130]);
sS = st(ch, sprintf('SAFE\nen: state = 4;  %% latched'), [380 470 190 70]);

t = Stateflow.Transition(ch);  t.Destination = sN;  t.DestinationOClock = 9;
t.SourceEndPoint = t.DestinationEndPoint - [30 0];
t.MidPoint = t.DestinationEndPoint - [15 0];
tr(ch, sN, sS, '[hard]', 1, 6, 9, [200 420], [150 470]);
tr(ch, sN, sL, '[want == 3]', 2, 12, 12, [475 40], [440 48]);
tr(ch, sN, sD, '[want == 2]', 3, 2, 10, [305 145], [270 125]);
tr(ch, sD, sS, '[hard]', 1, 6, 12, [], [490 430]);
tr(ch, sD, sL, '[want == 3]', 2, 2, 10, [645 145], [610 125]);
tr(ch, sD, sN, '[want < 2 && n_ok >= N_DER - 1]', 3, 8, 4, [305 290], [200 300]);
tr(ch, sL, sS, '[hard]', 1, 6, 3, [760 420], [775 470]);
tr(ch, sL, sN, '[want == 1 && n_ok >= N_LIMP - 1]', 2, 7, 5, [475 370], [250 385]);
tr(ch, sL, sD, '[want == 2 && n_ok >= N_LIMP - 1]', 3, 8, 4, [645 300], [590 315]);

a = Stateflow.Annotation(ch);
a.Text = sprintf(['Operating mode (same rules as decision_logic.m):\n' ...
    '- hard limit (T_core > 60 C, cell V out of range 1 s, CAN lost) -> SAFE, latched\n' ...
    '- stricter mode (want > state): immediately\n' ...
    '- looser mode: only after want < state for 10 s in a row (n_ok counts steps)\n' ...
    'Inputs want/hard come from the Decision block (stress index, limits).']);
a.Position = [40 580 760 90];
end

function d = dat(ch, name, scope, init)
d = Stateflow.Data(ch);
d.Name = name;
d.Scope = scope;
if ~isempty(init), d.Props.InitialValue = init; end
end

function x = st(ch, label, pos)
x = Stateflow.State(ch);
x.LabelString = label;
x.Position = pos;
end

function tr(ch, a, b, label, order, src_oc, dst_oc, mid, lab)
% src_oc/dst_oc: okun durum kutusuna bağlandığı saat yönü (12 = üst), mid: kavis noktası
t = Stateflow.Transition(ch);
t.Source = a;  t.Destination = b;
t.SourceOClock = src_oc;  t.DestinationOClock = dst_oc;
if ~isempty(mid), t.MidPoint = mid; end
t.LabelString = label;
t.ExecutionOrder = order;
t.LabelPosition = [lab 10*numel(label)*0.62 14];   % etiket konumu (genişlik ~ karakter sayısı)
end

%% ---- decision_logic.m'den decision_core.m üret (asıl dosyaya dokunmadan) ----
function make_decision_core(here)
src = fileread('C:\bitirme\simulink\decision_logic.m');
src = strrep(src, '\r\n', '\n');
hdr_old = '= decision_logic(';
assert(contains(src, hdr_old));
src = regexprep(src, '^function \[([^\]]*)\] = decision_logic\(', ...
    'function [$1, want_o, hard_o] = decision_core(', 'once', 'lineanchors');
src = regexprep(src, '(%#codegen\r?\n)', ...
    '$1want_o = 1;  hard_o = 0;   % decision_core: Stateflow girdileri (üretildi)\n', 'once');
src = regexprep(src, '(\nhard = [^\n]*;\r?\n)', '$1hard_o = double(hard);\n', 'once');
src = regexprep(src, '(\r?\nif want > D\.state)', '\nwant_o = want;$1', 'once');
assert(contains(src, 'hard_o = double(hard)') && contains(src, 'want_o = want;'));
hdr = sprintf(['%% DECISION_CORE  OTOMATİK ÜRETİLDİ (build_bms_v2): C:\\bitirme\\simulink\\decision_logic.m ile aynı,\n' ...
    '%% yalnız iki ek çıkış: want_o (istenen durum 1-3), hard_o (sert sınır). Elle düzenleme.\n']);
fid = fopen(fullfile(here, 'decision_core.m'), 'w', 'n', 'UTF-8');
fprintf(fid, '%s', [hdr src]);
fclose(fid);
end

%% ---- Yazı tipi: bloklar, sinyal adları, notlar, alanlar, Stateflow ----
function apply_font(mdl, fnt)
set_param(mdl, 'DefaultBlockFontName', fnt, 'DefaultLineFontName', fnt, ...
    'DefaultAnnotationFontName', fnt);
bl = find_system(mdl, 'LookUnderMasks', 'all', 'FindAll', 'on', 'Type', 'block');
for k = 1:numel(bl), set_param(bl(k), 'FontName', fnt); end
li = find_system(mdl, 'LookUnderMasks', 'all', 'FindAll', 'on', 'Type', 'line');
for k = 1:numel(li), set_param(li(k), 'FontName', fnt); end
an = find_system(mdl, 'LookUnderMasks', 'all', 'FindAll', 'on', 'Type', 'annotation');
for k = 1:numel(an), set_param(an(k), 'FontName', fnt); end
for ch = find(sfroot, '-isa', 'Stateflow.Chart')'
    if ~startsWith(ch.Path, mdl), continue; end
    ch.StateFont.Name = fnt;
    ch.TransitionFont.Name = fnt;
    % Stateflow notlarının yazı tipi salt okunur (chart StateFont'u izler)
end
end

%% ===================== Yardımcılar =====================
function h = blk(sys, lib, name, pos, varargin)
h = add_block(lib, [sys '/' name], 'Position', pos, varargin{:});
end

function s = sub(parent, name, pos, color)
s = [parent '/' name];
add_block('simulink/Ports & Subsystems/Subsystem', s, 'Position', pos, 'BackgroundColor', color);
end

function clear_sub(s)
% Boş Subsystem şablonundaki In1 -> Out1'i sil
delete_line(find_system(s, 'SearchDepth', 1, 'FindAll', 'on', 'Type', 'line'));
delete_block([s '/In1']);
delete_block([s '/Out1']);
end

function in(s, name, n, pos)
add_block('simulink/Sources/In1', [s '/' name], 'Position', pos, 'Port', num2str(n));
end

function out(s, name, n, pos)
add_block('simulink/Sinks/Out1', [s '/' name], 'Position', pos, 'Port', num2str(n));
end

function sw(s, name, pos)
add_block('simulink/Signal Routing/Switch', [s '/' name], 'Position', pos, ...
    'Criteria', 'u2 > Threshold', 'Threshold', '0.5');
end

function ln(sys, a, b, name)
h = add_line(sys, a, b, 'autorouting', 'smart');
if nargin > 3, set_param(h, 'Name', name); end
end

function ln2(sys, a, b)
% Kısa dal: 'smart' yönlendirme dolambaçlı yol çiziyorsa düz yönlendirme
add_line(sys, a, b, 'autorouting', 'on');
end

function logp(sys, b, port)
% Bir bloğun çıkış portunu signal logging'e ekle
ph = get_param([sys '/' b], 'PortHandles');
set_param(ph.Outport(port), 'DataLogging', 'on');
end

function mfn(s, name, pos, header, body)
% Bir .m dosyasını çağıran ince MATLAB Function bloğu (eski modelle aynı)
add_block('simulink/User-Defined Functions/MATLAB Function', [s '/' name], 'Position', pos);
cfg = get_param([s '/' name], 'MATLABFunctionConfiguration');
cfg.FunctionScript = sprintf('%s\n%%#codegen\n%s\nend\n', header, strrep(body, '%', '%%'));
set_param([s '/' name], 'BackgroundColor', 'green');
end

function cst(s, names, x, ybot)
% Ayar sabitleri c1..cN (model workspace değişkenleri), alt alta
for k = 1:numel(names)
    y = ybot - 25 * (numel(names) - k + 1);
    add_block('simulink/Sources/Constant', sprintf('%s/c%d', s, k), 'Position', [x+60 y x+140 y+16], ...
        'Value', names{k}, 'SampleTime', 'P.Ts');
end
end

function goto(s, tag, pos)
add_block('simulink/Signal Routing/Goto', [s '/goto ' tag], 'Position', pos, ...
    'GotoTag', tag, 'TagVisibility', 'local');
end

function nm = from(s, tag, pos)
% Aynı etiketten birden çok From: ad sonuna sayı eklenir (from meas, from meas1, ...)
nm = ['from ' tag];
k = 0;
while getSimulinkBlockHandle([s '/' nm]) > 0
    k = k + 1;
    nm = sprintf('from %s%d', tag, k);
end
add_block('simulink/Signal Routing/From', [s '/' nm], 'Position', pos, 'GotoTag', tag);
end

function sel(s, name, pos, sigs)
add_block('simulink/Signal Routing/Bus Selector', [s '/' name], 'Position', pos, 'OutputSignals', sigs);
end

function area(s, txt, pos, color)
% Alan rengi: rolün açık tonu (blokların arkasında kalır)
tint = struct('lightBlue', '[0.88 0.94 1.00]', 'orange', '[1.00 0.93 0.84]', ...
              'gray', '[0.93 0.93 0.93]', 'green', '[0.89 0.97 0.89]');
h = add_block('built-in/Area', [s '/' strrep(txt, '/', '//')], 'Position', pos);   % '/' ad içinde '//' yazılır
set_param(h, 'BackgroundColor', tint.(color));
end

function note(s, txt, xy, w)
% Sunum notu: beyaz kutulu açıklama metni
if nargin < 4, w = 400; end
a = Simulink.Annotation(s, txt);
a.Position = [xy(1) xy(2) xy(1)+w xy(2)+30];
a.FontSize = 11;
a.BackgroundColor = 'white';
a.DropShadow = 'on';
end

function mask(s, params, label)
m = Simulink.Mask.create(s);
for k = 1:size(params, 1)
    m.addParameter('Name', params{k,1}, 'Prompt', params{k,2}, 'Value', params{k,3}, 'Type', 'edit');
end
m.Description = label;   % ikon boş: port adları görünsün
end
