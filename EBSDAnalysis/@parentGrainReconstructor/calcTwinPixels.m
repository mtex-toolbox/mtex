function job = calcTwinPixels(job,varargin)
% host or twin pixel by pixel, after an energy reconstruction with a twin
%
% <parentGrainReconstructor.calcParentFromNeighborEnergy.html calcParentFromNeighborEnergy> and
% <parentGrainReconstructor.calcParentFromRegionEnergy.html calcParentFromRegionEnergy> with a
% twin give every child grain a member of its family, the host or one of its twins. A host and its
% twin share the variants on their common plane up to twice the angle between that plane and its
% counterpart in the child, and the misfit of a child grain does not tell the two apart where it
% holds laths of both. Every pixel of the child grains of a family then takes a member by minimising
%
%   E_px = sum_p u_p(x_p) + sum_pq w_pq V(x_p,x_q)
%
% u_p the cost of its child grain on the member per pixel, corrected by the misfit of the pixel
% itself (averaged over its child grain within radius), plus penalty where neither its child grain
% nor a neighbouring child grain of the family carries that member. The boundary between host and
% twin m costs lambda sqrt(e^2 cos^2 phi + sin^2 phi) per unit length, phi its angle to the trace of
% plane m, e = traceWeight, through the cut metric of a stencil of 3 steps, 4 on a hexagonal grid,
% inside a child grain and between two child grains alike, so that a step across the trace pays
% wherever it lies. A boundary can so run straight along the trace through child grains that hold
% laths of both host and twin. After the neighbour energy, two grains of a region whose hosts differ
% by more than its tolerance are of two parents, and the boundary between them costs nothing. The
% pixels of the retained parent grains take part at the cost of their grain, which keeps them on
% its member. Minimised by expansion moves, one minimal cut over all families per member.
%
% A child grain whose pixels take different members is cut along them, and every piece takes the
% host of the grain turned to its member as parent orientation. The pieces are the child grains of
% the job from then on, with new ids, in job.grains, job.grainsPrior and job.ebsdPrior, and
% job.revert does not join them. Run it before the grains are merged.
%
% Syntax
%   job.calcParentFromRegionEnergy('twin',CSL(3,job.csParent))
%   job.calcTwinPixels
%   parentEBSD = job.calcParentEBSD;
%   [parentGrains,parentEBSD] = job.calcParentGrainsPixel;
%
% Input
%  job - @parentGrainReconstructor after an energy reconstruction with a twin, on EBSD on a square
%        or hexagonal grid
%
% Output
%  job.grains        - the parent grains, a cut child grain in pieces
%  job.grains.twinId - 0 the host, 1-4 its twins
%  job.familyId      - family of every grain of job.grains, 0 for the grains of no family
%  job.familyHost    - host @orientation of every family
%
% Options
%  radius      - pixels over which the misfit of a pixel is averaged (default 2)
%  penalty     - cost per pixel of a member that no near child grain carries (default 0.5)
%  traceWeight - cost of a host-twin boundary along the trace, relative to lambda (default 1/8)
%  scale       - the scale k of the misfit after the neighbour energy (default 1); after the region
%                energy the scale it measured
%  alpha       - as in the <EBSD.calcGrains.html calcGrains> the grains are from, since the outlines of
%                all grains are drawn anew (default as there)
%
% See also
% parentGrainReconstructor.calcParentFromRegionEnergy parentGrainReconstructor.calcParentFromNeighborEnergy
% parentGrainReconstructor.calcParentEBSD parentGrainReconstructor.calcParentGrainsPixel
%

fm = job.familyModel;
assert(isstruct(fm) && numel(fm.model.members) > 1,'calcTwinPixels needs an energy reconstruction with a twin.');
assert(length(job.grains) == length(job.grainsPrior),'calcTwinPixels has to run before the grains are merged.');
assert(any(length(job.ebsdPrior.unitCell) == [4 6]),'calcTwinPixels needs EBSD on a square or hexagonal grid.');
model = fm.model; z = fm.z; host = fm.host; n = numel(z); M = model.members(:);

if isfield(fm,'S2')
  % after the region energy, the members and the hosts by child
  k = fm.k; St = fm.S2; St.Q = St.Q(z,:); St.H = St.H(z);
else
  % after the neighbour energy, the neighbours in a region whose hosts agree, the others are of two parents
  pairs = model.pairs; k = get_option(varargin,'scale',1);
  e = find(z(pairs(:,1)) == z(pairs(:,2))); e = e(angle(host(pairs(e,1)),host(pairs(e,2))) < fm.sigma);
  St = struct('H',host,'Q',host .* model.members,'e',e);
  St.D2 = model.dist(1:n,St.Q);
  St.U = model.a .* model.f(St.D2,k,1:n);
end
pm = minimizePixels(job,model,z,fm.member,St,k,varargin{:});

% cut every child grain that became a parent along the members of its pixels
ebsd = job.ebsdPrior; in = ebsd.grainId(:) > 0; isMeasured = in & ~isnan(ebsd.rotations(:));
old = zeros(length(ebsd),1); old(in) = job.grainsPrior.id2ind(ebsd.grainId(in));
tr = [false; job.isTransformed]; pm(~tr(old+1)) = 0;
[~,~,label] = unique([old pm(:)],'rows'); label(~in) = 0;
ebsd.grainId = reshape(label,size(ebsd));
[pieces,ebsd] = calcGrains(ebsd,'grainId',varargin{:});

% the grain and the member every piece is cut from, read at one of its measured pixels, 0 for a
% notIndexed pocket the new outlines leave open
px = find(ebsd.grainId(:) > 0); [~,o] = sort(isMeasured(px),'descend'); px = px(o);
[~,first] = unique(ebsd.grainId(px)); px = px(first); old = old(px); pm = pm(px); has = old > 0;

% every piece takes the host of its grain, turned to its member, the other grains stay as they are
node = zeros(length(job.grains)+1,1); node(job.grains.id2ind(model.id)+1) = 1:n; node = node(old+1); cut = pm > 0;
grains = inherit(pieces,job.grains,old);
grains.phaseId(has) = job.grains.phaseId(old(has));
grains.prop.meanRotation(has) = job.grains.prop.meanRotation(old(has));
grains.prop.meanRotation(cut) = rotation(host(node(cut)) .* M(pm(cut)));

% the family and the twin of every parent grain
pm(~cut & node > 0) = fm.member(node(~cut & node > 0)); in = node > 0 & grains.phaseId == job.parentPhaseId;
familyId = zeros(size(node)); familyId(in) = z(node(in));
grains.prop.twinId = nan(size(node)); grains.prop.twinId(in) = fm.twinId(sub2ind(size(fm.twinId),familyId(in),pm(in)));

job.ebsdPrior = ebsd; job.grainsPrior = inherit(pieces,job.grainsPrior,old); job.grains = grains.update;
job.mergeId = (1:length(grains)).'; job.familyId = familyId;

% votes, graph and model were of the grains before the cut
job.votes = []; job.graph = []; job.familyModel = [];

end

function grains = inherit(grains,from,ind)
% every property the pieces do not have themselves from the grain they are cut from
for fn = setdiff(fieldnames(from.prop),fieldnames(grains.prop)).'
  p = from.prop.(fn{1})(max(ind,1),:); if isfloat(p), p(ind == 0,:) = nan; end
  grains.prop.(fn{1}) = p;
end
end
