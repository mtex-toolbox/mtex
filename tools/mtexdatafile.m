function fname = mtexdatafile(name)
% path of a sample data file, downloaded on first use
%
% Syntax
%   fname = mtexdatafile('SmallIN100')
%   grains = grain3d.load(fname)
%   ebsd = EBSD3.load(fname)
%
% Input
%  name - name of the sample data
%
% Output
%  fname - path of the file
%
% See also
% mtexdata mtexDataPath

switch lower(name)
  case 'smallin100'
    fname = fullfile(mtexDataPath,'EBSD','SmallIN100_MeshStats.dream3d');
    url = 'https://github.com/mtex-toolbox/mtex-data/releases/download/v1/SmallIN100_MeshStats.dream3d';
  otherwise
    error('mtex:missingData','no sample data file called %s',name)
end

if isfile(fname), return; end

disp('  downloading data from ')
disp(' ');
disp(['   <a href="' url '">' url '</a>'])
disp(' ');
disp(['  and saving it to ',fname]);

% under another name until it is complete
movefile(websave([fname '.part'],url),fname);
