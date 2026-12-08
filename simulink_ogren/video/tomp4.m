function tomp4(dir_frames, out_file)
% Kare listesini (dosya, tekrar) MPEG-4 videoya yazar, 24 fps
v = VideoWriter(out_file, 'MPEG-4');
v.FrameRate = 24; v.Quality = 95;
open(v);
L = readlines(fullfile(dir_frames, 'list.txt'));
for k = 1:numel(L)
    if strlength(L(k)) == 0, continue; end
    p = split(L(k));
    im = imread(fullfile(dir_frames, char(p(1))));
    for r = 1:str2double(p(2)), writeVideo(v, im); end
end
close(v);
fprintf('ok %s\n', out_file);
end
