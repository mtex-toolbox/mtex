function ebsd = calcParentEBSD(job,varargin)
% reconstruct parent EBSD
%
% Syntax
%   job.calcParentEBSD
%
% Input
%  job - @parentGrainReconstructor
%
% Options
%  exactOR - enforce exact orientation relationship
%
% Output
%  ebsd - reconstructed parent @EBSD
%  ebsd.grainId   - ids to the reconstructed parent grains, also of the notIndexed pixels inside a merged one
%  ebsd.variantId - the variantId of the child phase
%  ebsd.packetId  - the packetId of the child phase
%  ebsd.fit       - fit of the reconstruction
%  ebsd.familyId, ebsd.twinId - job.familyId and job.grains.twinId of its grain, if the job has families

% copy prior EBSD
ebsd = job.ebsdPrior;

% compute new grainIds
ebsd.grainId(ebsd.grainId>0) = job.mergeId(ebsd.grainId(ebsd.grainId>0));

% the pixels on the boundaries a merge removed take the grain around them
isMerged = [false; job.numChilds > 1];
if any(isMerged)
  id = absorbInteriorPixels(ebsd,job.grains,ebsd.grainId,ebsd.lattice);
  isNew = ebsd.grainId(:) == 0 & isMerged(max(id(:),0)+1);
  ebsd.grainId(isNew) = id(isNew);
  ebsd.phaseId(isNew) = job.childPhaseId;
  ebsd.rotations(isNew) = nan;
end

% find Ids of grains that are either parent or child phase
isRecData = ebsd.phaseId == job.childPhaseId | ...
  ebsd.phaseId == job.parentPhaseId;

grainIds = max(1,ebsd.grainId);
grainIds(~isRecData) = 1;

% the pixels of misindexed parent grains
isOut = ebsd.phaseId == job.parentPhaseId & ebsd.grainId(:) > 0 & ...
  ismember(job.grains.phaseId(grainIds(:)),find(~[job.grains.CSList.isIndexed]));
ebsd.phaseId(isOut) = job.grains.phaseId(grainIds(isOut));

% consider only child pixels that have been reconstructed to parent
% grains
isNowParent = ebsd.phaseId == job.childPhaseId &...
  job.grains.phaseId(grainIds(:)) == job.parentPhaseId;

% maybe there is nothing to do
if nnz(isNowParent) == 0, return; end

% the parent orientation of the grain
ori = job.grains(ebsd.grainId(isNowParent)).meanOrientation;
if check_option(varargin,'exactOR')
  ori = calcParent(ebsd(isNowParent).orientations, ori, job.p2c);
end

% compute variantId
[vId,pId,~,fit] = calcVariantId(ori, ebsd(isNowParent).orientations, job.p2c);

% adjust parent and child orientations such that the misorientation is
% closest to the given OR job.p2c
ori = ori.project2FundamentalRegion .* inv(variants(job.p2c,vId)) * job.p2c;

% pixels without orientation have no variant
vId(isnan(fit)) = NaN;
pId(isnan(fit)) = NaN;

ebsd.prop.variantId = NaN(size(ebsd));
ebsd.prop.variantId(isNowParent) = vId;
ebsd.prop.packetId = NaN(size(ebsd));
ebsd.prop.packetId(isNowParent) = pId;

% setup parent ebsd
ebsd.prop.fit = nan(size(ebsd));
ebsd(isNowParent).orientations = ori;
ebsd.prop.fit(isNowParent) = fit;

% the family and the twin of the grain
if ~isempty(job.familyId)
  in = ebsd.grainId(:) > 0 & ebsd.phaseId(:) == job.parentPhaseId; ind = ebsd.grainId(in);
  ebsd.prop.familyId = zeros(size(ebsd)); ebsd.prop.familyId(in) = job.familyId(ind);
  ebsd.prop.twinId = nan(size(ebsd)); ebsd.prop.twinId(in) = job.grains.prop.twinId(ind);
end

end