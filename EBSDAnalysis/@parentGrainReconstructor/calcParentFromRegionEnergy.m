function job = calcParentFromRegionEnergy(job,varargin)
% parent orientations by regions of child grains with one host each
%
% Partitions the child grains into families, connected regions with one host orientation each,
% by minimising the region energy
%
%   E1 = sum_i a_i f_k(d_i) + lambda L
%
% where a_i is the area of child grain i in pixels, d_i its misfit to the nearest of the host of
% its family and the twins of the host, L the length of the boundary between families in units
% of the EBSD step, measured on job.grains as given, so smooth the grains first, and
%
%   f_k(d) = min((max(d - freeZone k,0) / (2 degree k))^2, cap)
%
% A measured parent grain without a neighbouring parent grain that no neighbouring child grain fits
% within 5 degree under the OR, directly or as a twin, is taken as misindexed: it becomes notIndexed
% in job.grains and in the parent map. The other parent grains of the map take part as grains whose
% only candidate parent orientation is their own: their misfit d_i is the angle to the nearest
% member of the host, priced by f_k without its free zone and its cap in both steps, since it is
% measured and not inferred through the OR, so that a retained grain stays on the member of its own
% orientation. They keep their orientation and only take a family and a member.
%
% The boundary cost lambda is set by hand. The default 8 is robust; it is too high only where the
% parent grains are small in steps of the map. A hint is 8 D / 140, D the area weighted mean equivalent
% circle diameter of the parent grains including their twins, in steps, from a first reconstruction.
%
% The scale k is the area weighted median misfit, over 1.6 degree, of the child grains of the
% parents holding three packets or more, each with a tenth of the area; three variants where the OR
% has no packets, a {111} plane of a cubic parent on a {110} plane of a cubic child; a median beyond
% the cap or over fewer than five parents measures nothing. Starting at k = 1 it is measured at the
% minimum and the energy minimised again, from the hosts proposed in the first pass, until k moves
% by less than 0.03, at most four times. k does not fall below 1, so it only widens the free zone. A
% pass that measures a larger k, or none, bounds k from below, one that measures a smaller k from
% above, and a measured k outside these bounds is replaced by their midpoint. If none can be
% measured and no pass bounds k from above, the current scale is kept. A k measured further on in
% the direction of the last move, by more than that move, ends the loop at the current scale where
% the product of the two moves exceeds 0.02, the roughness of the measure: the iteration diverges.
%
% With a twin, every child grain then takes a member of its family, the host or one of its twins,
% by minimising
%
%   E2 = sum_i a_i f_k(d_i) + sum_ij l_ij lambda_ij
%
% where d_i is the misfit of child grain i to its member, f_k is that of E1, and the second sum runs
% over the neighbours i, j of one family on different members, l_ij the length of their common
% boundary. Where a host child meets a child of the twin on plane m along a boundary within
% traceTolerance of the trace of that twin plane, and the plane is inclined by 25 degree or more to
% the section, lambda_ij is traceWeight lambda, otherwise lambda. The host of a family becomes the
% member holding the most area. <parentGrainReconstructor.calcTwinPixels.html calcTwinPixels> then
% chooses between host and twin pixel by pixel.
%
% Every child grain is transformed to its member of the host. With the flag localHost it is the host
% as the grains of the family around it see it, for parent grains whose orientation varies by more than a few
% degree: a mean over the family around the child grain. Each grain of the family
% enters with one of its own candidate parents: of those within 7.5 k degree of its member the one at which
% the candidates of the other grains of the family around it lie densest, turned back to the host. A
% grain within 3 s, s = 4 sqrt(median child area), counts by its area times a Gaussian of width s of
% its distance, in the density each of its candidates also by a Gaussian of 4 degree of its angle.
% <parentGrainReconstructor.mergeSimilar.html mergeSimilar> merges them into domains.
%
% Syntax
%   job.calcParentFromRegionEnergy
%
%   % annealing twins of austenite
%   job.calcParentFromRegionEnergy('twin',CSL(3,job.csParent))
%
%   % host or twin pixel by pixel
%   job.calcParentFromRegionEnergy('twin',CSL(3,job.csParent))
%   job.calcTwinPixels
%   parentEBSD = job.calcParentEBSD
%
%   job.calcParentFromRegionEnergy('boundaryCost',8,'scale',1)
%
%   % parent grains that are small in steps of the map
%   job.calcParentFromRegionEnergy('boundaryCost',3)
%
%   % parent grains whose orientation varies by more than a few degree
%   job.calcParentFromRegionEnergy('localHost')
%
%   % refit the OR on the reconstruction and repeat it
%   job.calcParentFromRegionEnergy('twin',CSL(3,job.csParent))
%   job.calcParent2Child
%   job.revert
%   job.calcParentFromRegionEnergy('twin',CSL(3,job.csParent))
%
% Input
%  job - @parentGrainReconstructor
%
% Output
%  job.grains      - the child grains transformed to parent grains
%  job.familyId    - family of every grain of job.grains, 0 for the grains of no family
%  job.familyHost  - host @orientation of every family
%  job.familyScale - the scale k
%  job.familyTwin  - the twin
%  job.grains.twinId - 0 the host, 1 to t the twin on that plane, above t a twin of a twin, NaN
%                  outside the families; for Sigma3 1-4 and 5-16
%  job.familyModel - the families and members calcTwinPixels and calcEnergyReliability start from
%
% Options
%  twin           - the twin as a mis@orientation of the parent (default none)
%  boundaryCost   - lambda (default 8)
%  freeZone       - misfit that costs nothing at k = 1 (default 2 degree)
%  cap            - largest cost of a misfit, reached at freeZone + 2 degree sqrt(cap) for k = 1 (default 6.25)
%  scale          - fixes k (default measured on the map)
%  traceWeight    - cost of a host-twin boundary along the trace, relative to lambda (default 1/32)
%  traceTolerance - largest angle between a boundary and the trace of the twin plane (default 20 degree)
%  retained       - whether the parent grains of the map take part (default true)
%
% Flags
%  localHost - the parent orientation varies within a family, see above
%
% References
%
% * R. Hielscher, <https://arxiv.org/abs/2612.43864 Parent grain
% reconstruction by energy minimisation>, arXiv, 2026
%
% See also
% parentGrainReconstructor.calcParentFromNeighborEnergy parentGrainReconstructor.calcTwinPixels
% parentGrainReconstructor.mergeSimilar parentGrainReconstructor.calcEnergyReliability
%

twin = get_option(varargin,'twin',[]);
excludeMisindexed(job,twin);
model = energyModel(job,varargin{:});
pC = progressCounter(1000,'caption',' minimising the energy of the families: ',varargin{:});
[z,H,k] = families(model,@(x) pC.show(x),varargin{:});
pC.show(1000);

% host and twins, the member holding the most area becomes the host
[member,S2] = minimizeTwins(model,z,H,k); isChild = job.isChild; nC = model.nChild;
node = job.grains.id2ind(model.id);
familyModel = struct('model',model,'z',z,'H',H,'member',member,'k',k,'S2',S2);

% orientations and twin ids of the members relative to the largest member
members = H(:) .* model.members;
nm = numel(model.members);
[~,best] = max(accumarray([z member],model.a,[numel(H) nm]),[],2);
H = members(sub2ind(size(members),(1:numel(H)).',best));
[~,byId] = twinMembers(twin,job.csParent); references = H(:) .* byId;
twinId = zeros(size(members));
for m = 1:nm
  [~,id] = min(angle(members(:,m),references),[],2);
  twinId(:,m) = id - 1;
end
grainMember = sub2ind(size(members),z,member);
ori = reshape(members(grainMember),[],1);

% the host of every grain, with localHost as the grains of its family around it see it
host = members(z,1); M = model.members(:);
if check_option(varargin,'localHost'), host = localHosts(model,z,member,ori,k); end

job.grains(isChild).meanOrientation = host(1:nC) .* M(member(1:nC));
job.grains = job.grains.update;
job.grains.prop.twinId = nan(length(job.grains),1);
job.grains.prop.twinId(node) = twinId(grainMember);

job.familyId = zeros(length(job.grains),1);
job.familyId(node) = z;
job.familyHost = H;
job.familyScale = k;
job.familyTwin = twin;
familyModel.host = host; familyModel.twinId = twinId;
job.familyModel = familyModel;

end


function [z,H,k] = families(model,show,varargin)
% step 1, with k measured at the minimum and minimised again until it settles, within the bounds of
% the passes, then the rich list at that scale; show the progress from 0 to 1000

lo = [0 450 725 975 990]/2; w = [450 275 250 15 9]/2;
start = (1:numel(model.a)).';
k = get_option(varargin,'scale',1);
[z,H,props] = minimizeFamilies(model,k,start,[],@(x) show(lo(1) + w(1)*x));

kHi = inf;
while ~check_option(varargin,'scale') && numel(k) < 5 && ...
    (numel(k) < 3 || abs(k(end) - k(end-1)) >= 0.03)
  g = model.scale(z,H);
  if ~(g < k(end)), kLo = k(end); else, kHi = k(end); end
  if isnan(g) && isinf(kHi) || g < 1 && isscalar(k), break; end % k does not fall below 1
  if ~(g >= kLo && g <= kHi), g = (kLo + kHi)/2; end
  % a move on in the direction of the last one and larger than it diverges
  if numel(k) > 1 && (g - k(end)) * diff(k(end-1:end)) > max(diff(k(end-1:end))^2, 0.02), break; end
  k(end+1) = g; %#ok<AGROW>
  p = numel(k);
  [z,H] = minimizeFamilies(model,k(end),start,props,@(x) show(lo(p) + w(p)*x));
end
k = k(end);
[z,H] = minimizeFamilies(model,k,z,[],@(x) show(500 + 500*x),H);

end
