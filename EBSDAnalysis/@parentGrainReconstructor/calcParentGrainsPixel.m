function [grains,ebsd] = calcParentGrainsPixel(job,varargin)
% parent grains from the pixel members of calcParentFromEnergy('region')
%
% <parentGrainReconstructor.calcParentFromEnergy.html calcParentFromEnergy> with the flag
% |pixel| gives every pixel of the child grains a member of its family, the host or one of its
% twins. Connected pixels with member orientations within the angle threshold form a parent grain.
%
% Each reconstructed pixel takes the orientation of its member for segmentation.
% Pixels whose child orientation fits the orientation relationship worse
% than |maxFit| (|parentEBSD.fit|), and parent pixels without orientation, are notIndexed. The
% closing of <EBSD.calcGrains.html calcGrains> fills them, and its option |straighten| draws the
% boundaries straight through them, so that a twin boundary runs straight along its trace through
% the pixels the measurement left uncertain.
%
% Syntax
%   [grains,ebsd] = job.calcParentGrainsPixel
%   [grains,ebsd] = job.calcParentGrainsPixel('maxFit',3.5*degree,'alpha',12)
%   grains = smoothBoundary(grains,curvatureFilter('smoothingLength',4));
%
% Input
%  job - @parentGrainReconstructor after calcParentFromEnergy('region')
%
% Output
%  grains - the parent grains, with grains.familyId and grains.twinId (0 the host, 1-4 its twins,
%           as job.grains.twinId), the orientation of every grain that of its member
%  ebsd   - the parent EBSD of <parentGrainReconstructor.calcParentEBSD.html calcParentEBSD>,
%           with grainId pointing to these grains. Unassigned pixels have grainId 0 and are notIndexed.
%
% Options
%  maxFit   - fit to the orientation relationship above which a pixel is notIndexed (default
%             3.5 degree)
%  angle, minPixel, alpha - of calcGrains (default 1 degree, 10, 12); every other option of
%             calcGrains is passed on, e.g. 'alphaCrack' or 'straighten',false
%
% See also
% parentGrainReconstructor.calcParentFromEnergy parentGrainReconstructor.calcParentEBSD
%

fm = job.familyModel;
if ~isstruct(fm) || ~isfield(fm,'pixelTwinId')
  error('calcParentGrainsPixel needs the pixel members of calcParentFromEnergy(''region'',...)');
end

ebsd = job.calcParentEBSD;
maxFit = get_option(varargin,'maxFit',3.5*degree);

% mask poor fits before closing the gaps between parent pixels
isParent = ebsd.phaseId == ebsd.cs2phaseId(job.csParent);
e = ebsd(isParent);
parent = fm.pixelParent(isParent);
retained = job.ebsdPrior.phaseId(isParent) == job.parentPhaseId;
good = e.prop.familyId > 0 & (e.prop.fit <= maxFit | retained) & ~isnan(parent.a);
% the child pixels segmented by the orientation of their member
members = fm.H(:) .* fm.model.members; m = fm.pixelMember(isParent); ch = m > 0 & ~retained;
parent(ch) = members(sub2ind(size(members),e(ch).prop.familyId,m(ch)));
e(good).orientations = parent(good);
e(~good) = 'notIndexed';

opt = delete_option(varargin,'maxFit',1);
[grains,eP] = calcGrains(e,'angle',degree,'minPixel',10,'alpha',12,opt{:});

% the family and the member of every grain: those of most of its pixels
g = eP.grainId; f = eP.prop.familyId; t = eP.prop.twinId;
ok = g > 0 & f > 0 & ~isnan(t); gi = grains.id2ind(g(ok));
grains.prop.familyId = accumarray(gi,f(ok),[length(grains) 1],@mode,0);
grains.prop.twinId = accumarray(gi,t(ok),[length(grains) 1],@mode,NaN);

grainId = zeros(size(ebsd));
grainId(isParent) = eP.grainId;
ebsd.grainId = grainId;

end
