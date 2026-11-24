function job = calcTwinsFromEnergy(job,varargin)
% host and twin domains inside the families of calcParentFromEnergy
%
% Inside every family of <parentGrainReconstructor.calcParentFromEnergy.html
% calcParentFromEnergy> every child grain takes a member, the host or one of its four Sigma3
% twins, by minimising
%
%   E2 = sum_i a_i f_k(d_i) + sum_ij l_ij lambda_ij
%
% where d_i is the misfit of child grain i to its member, f_k the cost of calcParentFromEnergy and
% the second sum runs over the neighbours i, j of one family on different members, l_ij the
% length of their common smoothed boundary. Where a host child meets a child of the twin on plane
% m along a boundary within traceTolerance of the trace of that {111} plane, and the plane is
% inclined by 30 degree or more to the section, lambda_ij is the first value of
% twinBoundaryCost, otherwise the second. Every child grain is then transformed to its member and
% the child grains are merged into the host and twin domains. The host of a family becomes the
% member holding the most area.
%
% Syntax
%   job.calcParentFromEnergy
%   job.calcTwinsFromEnergy
%
%   job.calcTwinsFromEnergy('twinBoundaryCost',[0.25 8],'traceTolerance',20*degree)
%
% Input
%  job - @parentGrainReconstructor
%
% Output
%  job.grains   - the host and twin domains as parent grains
%  job.mergeId  - connects job.grainsPrior -> job.grains
%  job.familyId   - family of every grain of job.grains, 0 for the grains outside the families
%  job.familyHost - the member of every family holding the most area
%  job.grains.twinId - 0 the host, 1-4 the twin on that {111} plane, 5 a twin of a twin, NaN outside the families
%
% Options
%  twinBoundaryCost - lambda_ij on and off the trace (default [0.25 8])
%  traceTolerance   - (default 20 degree)
%  freeZone, cap    - as in calcParentFromEnergy
%  scale            - k (default job.familyScale)
%
% See also
% parentGrainReconstructor.calcParentFromEnergy
%

assert(~isempty(job.familyId),'You need to compute families first, see calcParentFromEnergy!');

model = energyModel(job,varargin{:});
isChild = job.isChild;
z = job.familyId(isChild);
member = minimizeTwins(model,z,job.familyHost,get_option(varargin,'scale',job.familyScale));

ori = job.familyHost(z) .* model.members(member).';

% the member holding the most area becomes the host, the others its twins
[~,best] = max(accumarray([z member],model.a,[length(job.familyHost) 5]),[],2);
job.familyHost = job.familyHost .* model.members(best).';
[d,twinId] = min(angle(ori,job.familyHost(z) .* model.members),[],2);
twinId(d > 1*degree) = 6;

% transform every child grain to its member and merge the domains
job.grains(isChild).meanOrientation = ori;
job.grains = job.grains.update;
domain = z * 5 + member;
same = domain(model.pairs(:,1)) == domain(model.pairs(:,2));
[job.grains, mergeId] = merge(job.grains,model.id(model.pairs(same,:)),'calcMeanOrientation');

ind = job.grains.id2ind(mergeId);
job.familyId = accumarray(ind,job.familyId,[length(job.grains) 1],@max);
twin = nan(size(mergeId)); twin(isChild) = twinId - 1;
job.grains.prop.twinId = accumarray(ind,twin,[length(job.grains) 1],@max);
job.mergeId = mergeId(job.mergeId);

% votes and graph were of the grains before the merge
job.votes = [];
job.graph = [];

end
