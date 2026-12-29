function [meanRotation, GOS] = grainMeanRotation(ebsd,grainId)
% mean rotation and grain orientation spread of grains given by their pixels
%
% The pixels of a grain are averaged as those symmetrically equivalent
% rotations that are closest to a reference. Four pixels of the grain and
% then the mean itself serve as reference and the tightest average is kept.
%
% Syntax
%   [meanRotation, GOS] = grainMeanRotation(ebsd,grainId)
%
% Input
%  ebsd    - @EBSD
%  grainId - grain of each pixel, numbered from 1, 0 for none
%
% Output
%  meanRotation - @quaternion, one per grain
%  GOS          - mean angle of the pixels to the mean rotation
%
% See also
% EBSD/calcGrains EBSD3square/calcGrains

% the pixels grain by grain
[g,ind]  = sort(grainId(:));
ind      = ind(g>0);
g        = g(g>0);
numPixel = accumarray(g,1);
lastD    = cumsum(numPixel);
phaseId  = ebsd.phaseId(ind);
qEBSD    = quaternion(ebsd.rotations);
qEBSD    = reshape(qEBSD(ind),[],1);

meanRotation = qEBSD(lastD);
GOS          = inf(size(lastD));

for k = 0:4

  if k < 4
    ref = qEBSD(lastD - floor(k/4*numPixel));
  else
    ref = meanRotation;
  end

  q = qEBSD;
  for pId = ebsd.indexedPhasesId
    ndx = phaseId == pId;
    if ~any(ndx), continue; end
    q(ndx) = project2FundamentalRegion(q(ndx),ebsd.CSList(pId),ref(g(ndx)));
  end

  % a later average has to be better by more than rounding
  [m, spread] = accumarray(g,q);
  tighter = ~(spread >= GOS - 1e-6);
  meanRotation(tighter) = m(tighter);
  GOS(tighter) = spread(tighter);

end

end
