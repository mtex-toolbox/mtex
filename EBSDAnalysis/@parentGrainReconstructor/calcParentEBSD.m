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
%  ebsd - reconstructed parent @EBSD, the parent orientation per pixel after a pixel step
%  ebsd.grainId   - ids to the reconstructed parent grains
%  ebsd.variantId - the variantId of the child phase
%  ebsd.packetId  - the packetId of the child phase
%  ebsd.fit       - fit of the reconstruction
%  ebsd.familyId, ebsd.twinId - after calcParentFromEnergy('region'), the family and the member of
%                   every pixel (twinId 0 the host, 1-4 its twins, as job.grains.twinId)

% copy prior EBSD
ebsd = job.ebsdPrior;

% find Ids of grains that are either parent or child phase
isRecData = ebsd.phaseId == job.childPhaseId | ...
  ebsd.phaseId == job.parentPhaseId;

% compute new grainIds
ebsd.grainId(ebsd.grainId>0) = job.mergeId(ebsd.grainId(ebsd.grainId>0));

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

% parent orientation: the parent grain's, or the pixel's own where a pixel step gave one
ori = job.grains(ebsd.grainId(isNowParent)).meanOrientation;
fm = job.familyModel;
isPixel = isstruct(fm) && isfield(fm,'pixelParent') && numel(fm.pixelParent) == length(job.ebsdPrior);
if isPixel
  pp = fm.pixelParent(isNowParent); use = ~isnan(pp.a);
  ori(use) = pp(use);
end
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

% the family and the member of every pixel of the pixel level
if isPixel && isfield(fm,'pixelTwinId')
  ebsd.prop.familyId = reshape(fm.pixelFamily,size(ebsd));
  ebsd.prop.twinId = reshape(fm.pixelTwinId,size(ebsd));
  keep = isNowParent | ebsd.phaseId == job.parentPhaseId;
  ebsd.prop.familyId(~keep) = 0; ebsd.prop.twinId(~keep) = NaN;
end

end