function export_bms_v2_figures()
%EXPORT_BMS_V2_FIGURES  bms_v2 seviyelerini tez yazı tipiyle (LM Roman 10) dışa aktarır.
%   Simulink, Windows'a kullanıcı fontu olarak kurulan OTF Latin Modern'i çizemiyor (yedek
%   fonta düşüyor). Bu yüzden: 1) Simulink/Stateflow her seviyeyi SVG verir (metin metin olarak,
%   konum + genişlik bilgisiyle), 2) make_lm_figures.py yazı tipini LM Roman 10 yapar, punto
%   boyutunu Simulink'in ayırdığı genişliğe uydurur, Edge (başsız) ile vektör PDF ve 300 dpi PNG üretir.
%   Çıktı: figures/<ad>.svg, .pdf, .png   (ara çıktı figures/svg_raw/)

here = fileparts(mfilename('fullpath'));
raw  = fullfile(here, 'figures', 'svg_raw');
if ~exist(raw, 'dir'), mkdir(raw); end
load_system(fullfile(here, 'bms_v2.slx'));
clean_for_print('bms_v2');   % yalnız baskı için; model kaydedilmez (sonda kapatılır)
lv = { ...
    'bms_v2',                                    '0_top_level';
    'bms_v2/Driver - Scenario',                  '1_driver';
    'bms_v2/Battery Pack',                       '2_battery_pack';
    'bms_v2/Battery Pack/Average cell',          '2a_cell';
    'bms_v2/Battery Pack/Average cell/RC1 (fast)', '2b_rc_branch';
    'bms_v2/Battery Pack/Thermal',               '2c_thermal';
    'bms_v2/Battery Pack/Series string',         '2d_series_string';
    'bms_v2/Sensors - CAN',                      '3_sensors_can';
    'bms_v2/BMS',                                '4_bms'};
for k = 1:size(lv, 1)
    print(['-s' lv{k, 1}], '-dsvg', fullfile(raw, [lv{k, 2} '.svg']));
end
ch = find(sfroot, '-isa', 'Stateflow.Chart', 'Path', 'bms_v2/BMS/Operating mode');
sfprint(ch, 'svg', fullfile(raw, '4a_operating_mode_stateflow.svg'));

close_system('bms_v2', 0);   % baskı temizliği kaydedilmeden atılır

py = fullfile(here, 'make_lm_figures.py');
[st, msg] = system(sprintf('python -I -X utf8 "%s" "%s"', py, fullfile(here, 'figures')));
fprintf('%s', msg);
if st ~= 0, error('make_lm_figures.py failed'); end
end

function clean_for_print(mdl)
% Şekil kalabalığını azalt (modelin kendisi değişmez):
%  1) sinyal kaydı simgeleri: tüm çıkış portlarında DataLogging kapalı
%  2) maske oku ("look under mask"): maskeli alt sistemlerin maskesi kaldırılır
%     (Stateflow / MATLAB Function blokları hariç)
%  3) port adıyla aynı hat etiketi ("soc" portu + "SOC" hattı = "SSOC") silinir
op = find_system(mdl, 'LookUnderMasks', 'all', 'FindAll', 'on', 'Type', 'port', 'PortType', 'outport');
for k = 1:numel(op), set_param(op(k), 'DataLogging', 'off'); end
ss = find_system(mdl, 'LookUnderMasks', 'all', 'BlockType', 'SubSystem', 'Mask', 'on');
for k = 1:numel(ss)
    if strcmp(get_param(ss{k}, 'SFBlockType'), 'NONE')
        Simulink.Mask.get(ss{k}).delete;
    end
end
li = find_system(mdl, 'LookUnderMasks', 'all', 'FindAll', 'on', 'Type', 'line');
n = 0;
for k = 1:numel(li)
    nm = get_param(li(k), 'Name');
    if isempty(nm) || ~isempty(get_param(li(k), 'LineParent')) && get_param(li(k), 'LineParent') > 0
        continue;
    end
    labels = port_labels(li(k));
    if any(strcmpi(labels, nm))
        set_param(li(k), 'Name', '');
        n = n + 1;
    end
end
fprintf('print cleanup: %d duplicate line labels hidden\n', n);
end

function L = port_labels(h)
% Hattın iki ucunda görünen ad: alt sistem port adı, Outport/Goto/From adı/etiketi
L = {};
src = get_param(h, 'SrcBlockHandle');
if src > 0
    L = [L, side_label(src, get_param(get_param(h, 'SrcPortHandle'), 'PortNumber'), 'Outport')];
end
dst = get_param(h, 'DstBlockHandle');
dp  = get_param(h, 'DstPortHandle');
for j = 1:numel(dst)
    if dst(j) > 0 && dp(j) > 0
        L = [L, side_label(dst(j), get_param(dp(j), 'PortNumber'), 'Inport')]; %#ok<AGROW>
    end
end
end

function L = side_label(b, pn, kind)
L = {};
switch get_param(b, 'BlockType')
    case 'SubSystem'
        p = find_system(b, 'SearchDepth', 1, 'LookUnderMasks', 'all', 'BlockType', kind, 'Port', num2str(pn));
        if ~isempty(p), L = {get_param(p(1), 'Name')}; end
    case {'Outport', 'Inport'}
        L = {get_param(b, 'Name')};
    case {'Goto', 'From'}
        L = {get_param(b, 'GotoTag')};
end
end
