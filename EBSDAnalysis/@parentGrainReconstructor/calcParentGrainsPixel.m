function [grains,ebsd] = calcParentGrainsPixel(job,varargin)
% parent grains from the pixel members of calcParentFromEnergy('pixel')
%
% <parentGrainReconstructor.calcParentFromEnergy.html calcParentFromEnergy> with the flag
% |pixel| gives every pixel of the child grains a member of its family, the host or one of its
% twins. This function makes parent grains of them: the connected pixels of one family and one
% member form one parent grain, a host or a twin domain.
%
% Every parent pixel takes the orientation of its member, so that the grains are cut exactly
% where the member changes. Pixels whose child orientation fits the orientation relationship worse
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
%  job - @parentGrainReconstructor after calcParentFromEnergy('pixel')
%
% Output
%  grains - the parent grains, with grains.familyId and grains.twinId (0 the host, 1-4 its twins,
%           as job.grains.twinId), the orientation of every grain that of its member
%  ebsd   - the parent EBSD of <parentGrainReconstructor.calcParentEBSD.html calcParentEBSD>,
%           its grainId pointing to these grains (0 off the parent phase)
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
  error('calcParentGrainsPixel needs the pixel members of calcParentFromEnergy(...,''pixel'')');
end

ebsd = job.calcParentEBSD;
maxFit = get_option(varargin,'maxFit',3.5*degree);

% the parent pixels; those of a poor fit or without a member notIndexed, the others on the
% orientation of their member
isP = reshape(ebsd.phaseId == ebsd.cs2phaseId(job.csParent),[],1);
good = isP & reshape(ebsd.prop.fit <= maxFit,[],1) & reshape(ebsd.prop.familyId > 0,[],1);
e = ebsd;
e(good).orientations = fm.pixelParent(good);
e(isP & ~good) = 'notIndexed';

% calcGrains with the defaults of this function unless given
opt = delete_option(varargin,'maxFit',1);
def = {'angle',1*degree,'minPixel',10,'alpha',12};
for d = 1:2:numel(def)
  if ~check_option(opt,def{d}), opt = [opt,def(d:d+1)]; end %#ok<AGROW>
end
[grains,eP] = calcGrains(e(isP),opt{:});

% the family and the member of every grain: those of most of its pixels
g = eP.grainId; f = eP.prop.familyId; t = eP.prop.twinId;
ok = g > 0 & f > 0 & ~isnan(t); gi = grains.id2ind(g(ok));
grains.prop.familyId = accumarray(gi,f(ok),[length(grains) 1],@mode,0);
grains.prop.twinId = accumarray(gi,t(ok),[length(grains) 1],@mode,NaN);

ebsd.grainId(:) = 0;
ebsd.grainId(isP) = eP.grainId;

end
