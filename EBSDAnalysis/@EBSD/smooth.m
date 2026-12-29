function [ebsd,filter] = smooth(ebsd,varargin)
% smooth spatial EBSD 
%
% Syntax
%
%   ebsd = smooth(ebsd)
%
%   F = l1TVFilter
%   F.alpha = 2;
%   ebsd = smooth(ebsd, F, grains)
%   ebsd = smooth(ebsd, F, 'fill', mask)
%
% Input
%  ebsd   - @EBSD
%  F      - @EBSDFilter
%  grains - @grain2d, the outlines that decide the grain of an empty site
%
% Options
%  fill - true (default) to estimate the pixels without orientation as
%         <EBSD.fill.html fill> fills them, false to leave them NaN, or a
%         logical mask of the pixels of ebsd this is restricted to
%
% Description
% Orientations are smoothed within each grain, grainIds and phaseIds are
% kept. The filled pixels enter the filter without a data term.
%
% Example
%   mtexdata forsterite;
%   ebsd = ebsd('indexed');
%   % segment grains
%   [grains,ebsd] = calcGrains(ebsd,'minPixel',4);
%
%   % find largest grains
%   largeGrains = grains(grains.numPixel>800);
%   ebsd = ebsd(largeGrains(1));
%
%   figure
%   plot(largeGrains(1).boundary,'linewidth',2)
%   hold on
%   oM = ipfHSVKey(ebsd);
%   oM.ipfDirection = mean(ebsd.orientations) * oM.whiteCenter;
%   oM.colorStretching = 50;
%   plot(ebsd,oM.orientation2color(ebsd.orientations))
%   hold off
%
%   ebsd_smoothed = smooth(ebsd);
%   plot(ebsd_smoothed('indexed'),oM.orientation2color(ebsd_smoothed('indexed').orientations))
%   hold on
%   plot(largeGrains(1).boundary,'linewidth',2)
%   hold off

% The filters are image algorithms - they work on a matrix of orientations -
% so the data has to be gridded for the duration. onGrid does that and hands
% the result back in the caller's own class, instead of everyone who calls
% smooth silently receiving an @EBSDsquare.
% a mask is carried through the gridding as a property
mask = get_option(varargin,'fill',true,{'logical','double'});
if ~isscalar(mask), ebsd.prop.fillMask = double(reshape(mask,size(ebsd))); end

[ebsd,filter] = onGrid(ebsd,@(eG) doSmooth(eG,varargin{:}), ...
  'grid',varargin,varargin{:});

end

% =========================================================================
function [ebsd,filter] = doSmooth(ebsd,varargin)

% the pixels without orientation, and which of them to estimate, all by default
rot0 = ebsd.rotations;
missing = isnan(rot0) | reshape(~ebsd.isIndexed,size(rot0));
estimate = get_option(varargin,'fill',true,{'logical','double'});
if isfield(ebsd.prop,'fillMask')
  estimate = ebsd.prop.fillMask == 1;
  ebsd.prop = rmfield(ebsd.prop,'fillMask');
end

% set ebsd.quality to zero for the pixels without orientation
if ~isfield(ebsd.prop,'quality'), ebsd.prop.quality = ones(size(ebsd)); end
ebsd.prop.quality(missing) = 0;

grains = getClass(varargin,'grain2d',[]);
if ~isscalar(estimate)
  ebsd = fill(ebsd,grains,estimate(:));
elseif estimate
  ebsd = fill(ebsd,grains);
end

% read input
filter = getClass(varargin,'EBSDFilter',splineFilter);
filter.isHex = isa(ebsd,'EBSDhex');
if filter.isHex, filter.dx = ebsd.dx; else, filter.dx = norm(ebsd.d1); end

% if possible smooth each grain separately 
% otherwise each phase separately
try
  grainId = ebsd.grainId;
catch
  grainId = reshape(ebsd.phaseId,size(ebsd));
end

% the half-quadratic filter solves all grains at once
if isa(filter,'l1TVFilter') && ~strcmpi(filter.method,'proximal')
  rot = filter.smoothMap(ebsd,grainId);
  rot(missing & ~estimate) = rot0(missing & ~estimate);
  ebsd.rotations = rot;
  return
end

% extract some locale variables
CSList = ebsd.CSList;
rot = ebsd.rotations;

[grainIds,pos] = unique(grainId(:));
pos = pos(~isnan(grainIds) & grainIds >0);
grainIds = grainIds(~isnan(grainIds) & grainIds >0).';
phaseIds = ebsd.phaseId(pos).';
%grainIds = grainIds(grainIds>0).';

% find the largest grain
[~,m] = max(accumarray(grainId(grainId>0),1));

% and sort it first
if m>1
  phaseIds = [phaseIds(grainIds==m),phaseIds(grainIds~=m)];
  grainIds = [m,grainIds(grainIds~=m)];
end

% loop through all grains or phases
pC = progressCounter(length(grainIds),'caption',' denoising EBSD data: ');
for id = 1:length(grainIds)
 
  % the values to be smoothed
  ind = grainId == grainIds(id); 

  % maybe there is nothing to do
  if ~any(ind(:)), continue; end

  % local coordinates in a local rectangular grid
  [irow,icol] = find(ind);
  minCol = min(icol); nCol = 1 + max(icol) - minCol;
  minRow = min(irow); 
  if filter.isHex, minRow = minRow - iseven(minRow); end
  nRow = 1 + max(irow) - minRow;
  indLocal = sub2ind([nRow,nCol],irow - minRow + 1,icol - minCol + 1);
    
  % skip small grains
  if nnz(ind)<5 || nRow < 2 || nCol < 2 || all(isnan(rot.a(ind)))
    continue, 
  end
    
  % generate orientation grid
  ori = orientation.nan(nRow,nCol,CSList(phaseIds(id)));
  ori(indLocal) = rot(ind);
  
  % extract quality
  quality = zeros(nRow,nCol);
  quality(indLocal) = ebsd.prop.quality(ind);
    
  % perform smoothing
  ori = filter.smooth(ori,quality);
      
  % store as rotations
  rot(ind) = ori(indLocal);

  pC.show(id);

end

vdisp('',varargin{:});

% store to EBSD variable, the pixels not to estimate as they were
rot(missing & ~estimate) = rot0(missing & ~estimate);
ebsd.rotations = rot;

% the notIndexed padding, and the decision of what class to hand back,
% are onGrid's job now

end
