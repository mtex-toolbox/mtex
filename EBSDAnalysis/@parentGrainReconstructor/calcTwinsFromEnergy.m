function job = calcTwinsFromEnergy(job,varargin)
% host and twin domains inside the families of calcParentFromEnergy
%
% Inside every family of <parentGrainReconstructor.calcParentFromEnergy.html
% calcParentFromEnergy> every child grain takes a member, the host or one of its twins, by
% minimising
%
%   E2 = sum_i a_i f_k(d_i) + sum_ij l_ij lambda_ij
%
% where d_i is the misfit of child grain i to its member, f_k the cost of calcParentFromEnergy and
% the second sum runs over the neighbours i, j of one family on different members, l_ij the
% length of their common boundary. Where a host child meets a child of the twin on plane
% m along a boundary within traceTolerance of the trace of that twin plane, and the plane is
% inclined by 30 degree or more to the section, lambda_ij is the first value of
% twinBoundaryCost, otherwise the second. The host of a family becomes the member holding the most
% area. Every child grain is then transformed, as by calcParentFromVote, to the parent orientation
% its own variant of the OR nearest its member predicts, so that the spread of the parent
% orientation within a domain remains visible.
%
% Syntax
%   job.calcParentFromEnergy
%   job.calcTwinsFromEnergy
%   job.mergeSimilar
%
%   job.calcTwinsFromEnergy('twinBoundaryCost',[0.25 8],'traceTolerance',20*degree)
%
% Input
%  job - @parentGrainReconstructor
%
% Output
%  job.grains     - the child grains transformed to parent grains
%  job.familyHost - the member of every family holding the most area
%  job.grains.twinId - 0 the host, 1 to t the twin on that plane, above t a twin of a twin, NaN
%                  outside the families; for Sigma3 1-4 and 5-16
%
% Options
%  twinBoundaryCost - lambda_ij on and off the trace (default [0.25 8])
%  traceTolerance   - (default 20 degree)
%  freeZone, cap    - as in calcParentFromEnergy
%  scale            - k (default job.familyScale)
%
% See also
% parentGrainReconstructor.calcParentFromEnergy parentGrainReconstructor.mergeSimilar
%

assert(~isempty(job.familyId),'You need to compute families first, see calcParentFromEnergy!');

model = energyModel(job,varargin{:});
isChild = job.isChild;
z = job.familyId(isChild);
member = minimizeTwins(model,z,job.familyHost,get_option(varargin,'scale',job.familyScale));

ori = job.familyHost(z) .* reshape(model.members(member),[],1);

% the member holding the most area becomes the host; twinId says which member of it a child is on
[~,best] = max(accumarray([z member],model.a,[length(job.familyHost) numel(model.members)]),[],2);
job.familyHost = job.familyHost .* reshape(model.members(best),[],1);
T = model.members(2:end); nt = numel(T); T = T(:) .* T(:).';
[~,twinId] = min(angle(ori,job.familyHost(z) .* [model.members, T(~eye(nt)).']),[],2);

% every child grain to the parent orientation of its variant nearest its member
[~,v] = min(angle(model.cand,ori),[],2);
job.grains(isChild).meanOrientation = ...
  project2FundamentalRegion(model.cand(sub2ind(size(model.cand),(1:numel(z)).',v)),ori);
job.grains = job.grains.update;
job.grains.prop.twinId = nan(length(job.grains),1);
job.grains.prop.twinId(isChild) = twinId - 1;

end
