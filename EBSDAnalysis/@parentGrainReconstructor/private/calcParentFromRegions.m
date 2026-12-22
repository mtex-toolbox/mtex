function job = calcParentFromRegions(job,varargin)
% the energy of calcParentFromEnergy(...,'region'): regions of child grains with one host each
%
% Partitions the child grains into families, connected regions with one host orientation each,
% by minimising
%
%   E1 = sum_i a_i f_k(d_i) + lambda L
%
% where a_i is the area of child grain i in pixels, d_i its misfit to the nearest of the host of
% its family and the twins of the host, L the length of the boundary between families in units
% of the EBSD step, measured on job.grains as given, so smooth the grains first, and
%
%   f_k(d) = min((max(d - freeZone k,0) / (2 degree k))^2, ((cap - freeZone) / 2 degree)^2)
%
% Retained parent grains take part as grains whose only candidate parent orientation is their own:
% their misfit d_i is the angle to the nearest member of the host, priced by f_k without its free
% zone and its cap in both steps, since it is measured and not inferred through the OR, so that a
% retained grain stays on the member of its own orientation. The boundary between a child and a
% retained grain counts in L up to five times, by 1 + 4 max(0, 1 - d/cap) with d the misfit of the
% child to the retained grain under the OR, so that the children next to a retained grain join its
% family and its member where they fit it. A retained grain without a retained neighbour that no
% neighbouring child fits within twinCap under the OR, the host or a twin of the retained grain, is
% taken as misindexed and pays no misfit, so that it lies as an island in the family around it.
% They keep their orientation and only take a family and a member.
%
% The boundary cost lambda is 0.11 D / h, with h^2 the area of one pixel and D the mean equivalent
% circle diameter of the parent grains including their twins. Unless given, D is measured on the
% pixels of the families that step 1 finds at lambda 8, and step 1 is repeated at its lambda.
%
% The scale k is the area weighted median misfit, over 1.6 degree, of the child grains of the
% parents holding three packets or more, each with a tenth of the area; three variants where the OR
% has no packets, a {111} plane of a cubic parent on a {110} plane of a cubic child; a median beyond
% the cap measures nothing. Starting at k = 1 it is measured at the minimum and the energy minimised
% again, from the hosts proposed in the first pass, until k moves by less than 0.03, at most four
% times. A pass that measures a larger k, or none, bounds k from below, one that measures a smaller
% k from above, and a measured k outside these bounds is replaced by their midpoint. If none can be
% measured and no pass bounds k from above, the current scale is kept. A k measured further on in
% the direction of the last move, by more than that move, ends the loop at the current scale where
% the product of the two moves exceeds 0.02, the roughness of the measure: the iteration diverges.
%
% With a twin, every child grain then takes a member of its family, the host or one of its twins,
% by minimising
%
%   E2 = sum_i (a_i f_k(d_i) + v_i) + sum_ij l_ij lambda_ij
%
% where d_i is the misfit of child grain i to its member, f_k has its cap at twinCap, and the
% second sum runs over the neighbours i, j of one family on different members, l_ij the length of
% their common boundary.
% The lamella vote v_i lets the children of a family that fit only the host or only twin m decide
% between the two where a child fits both: each votes for its member at the other children of
% the family, weighted by a Gaussian of their displacement, 6 s along and 0.8 s across the trace
% of plane m, s the square root of the median child area; where host and twin m both lie within
% 3 degree k of a child and the plane is inclined by 25 degree or more to the section, v_i on twin
% m is -lamellaVote a_i (N_twin - N_host) / (1 + N_twin + N_host).
% Where a host child meets a child of the twin on plane m along a boundary within traceTolerance
% of the trace of that twin plane, and the plane is inclined by 25 degree or more to the section,
% lambda_ij is the first value of twinBoundaryCost, otherwise the second.
%
% E2 is then minimised once more with costs estimated from the members found. Off the trace, a host-twin boundary
% costs half the second value where the twin side lies in or next to a core, three connected child
% grains or more on that twin. With p the area share of the child grains off the member of most
% area of their family, every other member costs a_i max(0, log(0.05 / p)) more. A member holding
% n >= 3 child grains of a family moves to (1 - rho) h + rho mu, rho = n / (n + 3), mu the area
% weighted mean of their candidate parent orientations nearest h, and d_i is measured against it.
% Last, every connected set of two child grains or more of one family that fit another member better
% than their own moves to it at once where E2 falls, the cores taken from the new members, so that a
% lamella can form as a whole. The host of a family becomes the member holding the most area.
%
% Every child grain is transformed, as by calcParentFromVote, to the parent orientation one of its
% own variants of the OR predicts, so that the spread of the parent orientation within a domain
% remains visible: of the variants within 1.5 twinCap k of its member the one at which the variants
% of the other child grains and retained parent grains of its family around it lie densest, all
% turned back to the host. A grain within 3 s, s = 4 sqrt(median child area), counts by its area
% times a Gaussian of width s of its distance, each of its variants by a Gaussian of 4 degree of its
% angle. Where a parent grain spreads in orientation, a child so takes the variant the child grains
% around it agree with rather than the one nearest the single member of its family, and the one
% nearest its member where no grain of its family lies near.
% <parentGrainReconstructor.mergeSimilar.html mergeSimilar> merges them into domains.
%
% With the flag pixel, step 2 is then refined pixel by pixel: every pixel of the child grains of a
% family takes a member by minimising
%
%   E_px = sum_p u_p(x_p) + sum_pq w_pq V(x_p,x_q)
%
% u_p the cost of its child on the member per pixel, corrected by the misfit of the pixel itself
% (averaged over its child within pixelRadius), plus pixelSupport where neither its child nor a
% neighbouring child of the family carries that member. The boundary between host and twin m costs
% twinBoundaryCost(2) sqrt(e^2 cos^2 phi + sin^2 phi) per unit length, phi its angle to the trace of
% plane m, through the cut metric of a stencil of pixelStencil steps, e = pixelTrace, inside a child
% grain and between two child grains alike, so that a step across the trace pays wherever it lies. A boundary can
% so run straight along the trace through child grains that hold laths of both host and twin. The
% child grains and job.grains stay as they are. calcParentEBSD gives every pixel the host of its family
% as the child grains around it see it, turned to the pixel's own member: the parents of the grains of
% the family turned back to the host, averaged with the same weights by area and distance, so
% that the pixels follow the parent where it spreads within a family. The pixels of the retained
% parent grains take part at the cost of their grain, which keeps them on its member, so that the
% boundary between a child and a retained grain costs what it costs in step 2. Minimised by
% expansion moves, one minimal cut over all families per member.
%
% Syntax
%   job.calcParentFromEnergy('region')
%
%   % annealing twins of austenite
%   job.calcParentFromEnergy('region','twin',CSL(3,job.csParent))
%
%   job.calcParentFromEnergy('region','boundaryCost',8,'scale',1)
%
%   % parent grains of about 50 um across, with the map in um
%   job.calcParentFromEnergy('region','parentSize',50)
%
% Input
%  job - @parentGrainReconstructor
%
% Output
%  job.grains      - the child grains transformed to parent grains
%  job.familyId    - family of every grain of job.grains, 0 for the grains of no family
%  job.familyHost  - host @orientation of every family
%  job.familyScale - the scale k
%  job.familyModel.parentSize - D, measured or given, empty with boundaryCost
%  job.familyTwin  - the twin
%  job.grains.twinId - 0 the host, 1 to t the twin on that plane, above t a twin of a twin, NaN
%                  outside the families; for Sigma3 1-4 and 5-16
%  job.familyModel.pixelMember, pixelParent, pixelTwinId, pixelFamily - with pixel, the member
%                  (1 the host of step 1, 0 none), the parent @orientation, the twinId (as
%                  job.grains.twinId, against the final host) and the family of every pixel of
%                  job.ebsdPrior; <parentGrainReconstructor.calcParentEBSD.html calcParentEBSD>
%                  passes them on, <parentGrainReconstructor.calcParentGrainsPixel.html
%                  calcParentGrainsPixel> makes parent grains of them
%
% Options
%  twin         - the twin as a mis@orientation of the parent (default none)
%  retained     - whether the parent grains of the map take part (default true)
%  freeZone     - misfit that costs nothing (default 2 degree)
%  cap          - misfit from which the cost in E1 is constant (default 7 degree)
%  twinCap      - the same in E2 (default 5 degree)
%  boundaryCost - lambda (default from parentSize)
%  parentSize   - D in the units of the map (default measured at lambda 8)
%  scale        - fixes k (default measured on the map)
%  twinBoundaryCost - lambda_ij on and off the trace (default boundaryCost*[1/32 1])
%  traceTolerance   - (default 20 degree)
%  twinPasses       - minimisations of E2 (default 2), with 0 every child grain starts on the member
%                     it fits best and only the pixel step decides, with pixel only
%  lamellaVote      - weight of the lamella vote (default 1, 0 for none)
%  lamellaMove      - the moves of whole lamellae at the end of step 2 (default true)
%  pixelSupport     - with pixel, price per pixel of a member that no near child carries (default 0.5)
%  pixelTrace       - with pixel, the price along the trace of a host-twin boundary (default 1/8)
%  pixelStencil, pixelRadius, pixelMisfit, pixelRounds - (default 3 or 4 on a hexagonal grid, 2, 1, 2)
%
% Flags
%  pixel - step 2 refined at pixel level (needs a twin and EBSD on a square or hexagonal grid)
%
% See also
% parentGrainReconstructor.mergeSimilar parentGrainReconstructor.calcEnergyReliability
% parentGrainReconstructor.calcParentFromVote
%

twin = get_option(varargin,'twin',[]);
if check_option(varargin,'pixel')
  assert(~isempty(twin) && any(length(job.ebsdPrior.unitCell) == [4 6]),...
    'Pixel reconstruction needs a twin and EBSD on a square or hexagonal grid.');
end
% without boundaryCost and parentSize a first pass at lambda 8 measures D on its families
sized = check_option(varargin,{'boundaryCost','parentSize'});
if ~sized, varargin = [varargin,'boundaryCost',8]; end
model = energyModel(job,varargin{:});
pC = progressCounter(1000,'caption',' minimising the energy of the families: ',varargin{:});
[z,H,k,props] = families(model,[],@(x) pC.show(x / (2 - sized)),varargin{:});
if ~sized
  varargin(end-1:end) = {'parentSize',model.h * mean(2*sqrt(accumarray(z,model.a)/pi))};
  model = energyModel(job,varargin{:});
  [z,H,k] = families(model,props,@(x) pC.show(500 + x/2),varargin{:});
end
pC.show(1000);

% host and twins, the member holding the most area becomes the host
[member,S2] = minimizeTwins(model,z,H,k,get_option(varargin,'twinPasses',2)); isChild = job.isChild; nC = model.nChild;
node = job.grains.id2ind(model.id);
familyModel = struct('model',model,'id',model.id,'z',z,'H',H,'member',member,'k',k,...
  'parentSize',get_option(varargin,'parentSize',[]));

if check_option(varargin,'pixel')
  % the members and the hosts by child
  S2.Q = S2.Q(z,:); S2.H = S2.H(z);
  [pm,info] = minimizePixels(job,model,z,member,S2,k,varargin{:});
  if get_option(varargin,'twinPasses',2) == 0
    % a child takes the member most of its pixels carry
    on = pm > 0; W = accumarray([info.child(on) pm(on)],1,[numel(z) numel(model.members)]);
    [n,m] = max(W,[],2); on = n > 0 & (1:numel(z)).' <= nC; member(on) = m(on);
    familyModel.member = member;
  end
end

% orientations and twin ids of the members relative to the largest member
members = H(:) .* model.members;
nm = numel(model.members);
[~,best] = max(accumarray([z member],model.a,[numel(H) nm]),[],2);
H = members(sub2ind(size(members),(1:numel(H)).',best));
twins = model.members(2:end);
pairs = twins(:) .* twins(:).';
references = H(:) .* [model.members, pairs(~eye(numel(twins))).'];
twinId = zeros(size(members));
for m = 1:nm
  [~,id] = min(angle(members(:,m),references),[],2);
  twinId(:,m) = id - 1;
end
grainMember = sub2ind(size(members),z,member);
ori = reshape(members(grainMember),[],1);

% every child grain to its candidate parent where those of its family around it lie densest
[P,W] = localParents(model,z,member,ori,k);

if check_option(varargin,'pixel')
  use = pm > 0;
  family = zeros(size(pm));
  family(use) = z(info.child(use));
  pixelMember = sub2ind(size(members),family(use),pm(use));
  parent = orientation(quaternion.nan(numel(pm),1),job.csParent);
  % the host of every grain turned back from its parent, averaged over the grains of its family
  % with the weights of localParents
  M = model.members(:);
  q = quaternion(P .* inv(M(member))); q = q .* sign(dot(q,quaternion(familyModel.H(z))));
  Q = W * [q.a q.b q.c q.d];
  host = orientation(normalize(quaternion(Q(:,1),Q(:,2),Q(:,3),Q(:,4))),job.csParent);
  % every pixel the local host of its child grain, turned to its own member
  parent(use) = host(info.child(use)) .* M(pm(use));
  pixelTwinId = nan(size(pm));
  pixelTwinId(use) = twinId(pixelMember);
  % the pixels of the retained parent grains keep their orientation and take the member of their grain
  gid = job.ebsdPrior.grainId(:); r = find(job.ebsdPrior.phaseId(:) == job.parentPhaseId & gid > 0);
  loc = zeros(max(job.grains.id)+1,1); loc(model.id+1) = 1:numel(model.id);
  nr = loc(job.grains.id(job.mergeId(job.grainsPrior.id2ind(gid(r))))+1); r = r(nr > 0); nr = nr(nr > 0);
  family(r) = z(nr); parent(r) = orientation(job.ebsdPrior.rotations(r),job.csParent); pixelTwinId(r) = twinId(grainMember(nr));
  familyModel.pixelMember = pm;
  familyModel.pixelParent = parent;
  familyModel.pixelFamily = family;
  familyModel.pixelTwinId = pixelTwinId;
  familyModel.pixelInfo = info;
end

job.grains(isChild).meanOrientation = P(1:nC);
job.grains = job.grains.update;
job.grains.prop.twinId = nan(length(job.grains),1);
job.grains.prop.twinId(node) = twinId(grainMember);

job.familyId = zeros(length(job.grains),1);
job.familyId(node) = z;
job.familyHost = H;
job.familyScale = k;
job.familyTwin = twin;
job.familyModel = familyModel;

end


function [z,H,k,props] = families(model,props,show,varargin)
% step 1, with k measured at the minimum and minimised again until it settles, within the bounds of
% the passes; show the progress from 0 to 1000

lo = [0 450 725 975 990]; w = [450 275 250 15 9];
start = (1:numel(model.a)).';
k = get_option(varargin,'scale',1);
[z,H,props] = minimizeFamilies(model,k,start,props,@(x) show(lo(1) + w(1)*x));

kLo = 0; kHi = inf;
while ~check_option(varargin,'scale') && numel(k) < 5 && ...
    (numel(k) < 3 || abs(k(end) - k(end-1)) >= 0.03)
  g = model.scale(z,H);
  if ~(g < k(end)), kLo = k(end); else, kHi = k(end); end
  if isnan(g) && isinf(kHi), break; end
  if ~(g >= kLo && g <= kHi && g > 0), g = (kLo + kHi)/2; end
  % a move on in the direction of the last one and larger than it diverges
  if numel(k) > 1 && (g - k(end)) * diff(k(end-1:end)) > max(diff(k(end-1:end))^2, 0.02), break; end
  k(end+1) = g; %#ok<AGROW>
  p = numel(k);
  [z,H] = minimizeFamilies(model,k(end),start,props,@(x) show(lo(p) + w(p)*x));
end
k = k(end);

end
