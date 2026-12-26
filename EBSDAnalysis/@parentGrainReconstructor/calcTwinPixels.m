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
% job.grains stay as they are. <parentGrainReconstructor.calcParentEBSD.html calcParentEBSD>
% gives every pixel the host of its child grain turned to the pixel's own member,
% <parentGrainReconstructor.calcParentGrainsPixel.html calcParentGrainsPixel> makes parent grains of
% them. Run it before the grains are merged.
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
%  job.familyModel.pixelMember, pixelParent, pixelTwinId, pixelFamily - the member (1 the host,
%                  0 none), the parent @orientation, the twinId (0 the host, 1-4 its twins, as
%                  job.grains.twinId) and the family of every pixel of job.ebsdPrior
%
% Options
%  radius      - pixels over which the misfit of a pixel is averaged (default 2)
%  penalty     - cost per pixel of a member that no near child grain carries (default 0.5)
%  traceWeight - cost of a host-twin boundary along the trace, relative to lambda (default 1/8)
%  scale       - the scale k of the misfit after the neighbour energy (default 1); after the region
%                energy the scale it measured
%
% See also
% parentGrainReconstructor.calcParentFromRegionEnergy parentGrainReconstructor.calcParentFromNeighborEnergy
% parentGrainReconstructor.calcParentEBSD parentGrainReconstructor.calcParentGrainsPixel
%

fm = job.familyModel;
assert(isstruct(fm) && numel(fm.model.members) > 1,'calcTwinPixels needs an energy reconstruction with a twin.');
assert(isequal(job.mergeId,fm.mergeId),'calcTwinPixels has to run before the grains are merged.');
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
[pm,info] = minimizePixels(job,model,z,fm.member,St,k,varargin{:});

% every pixel the host of its child grain, turned to its own member
use = pm > 0; family = zeros(size(pm)); family(use) = z(info.child(use));
parent = orientation(quaternion.nan(numel(pm),1),job.csParent);
parent(use) = host(info.child(use)) .* M(pm(use));
pixelTwinId = nan(size(pm));
if isfield(fm,'S2')
  pixelTwinId(use) = fm.twinId(sub2ind(size(fm.twinId),family(use),pm(use)));
  % the pixels of the retained parent grains keep their orientation and take the member of their grain
  gid = job.ebsdPrior.grainId(:); r = find(job.ebsdPrior.phaseId(:) == job.parentPhaseId & gid > 0);
  loc = zeros(max(job.grains.id)+1,1); loc(model.id+1) = 1:numel(model.id);
  nr = loc(job.grains.id(job.mergeId(job.grainsPrior.id2ind(gid(r))))+1); r = r(nr > 0); nr = nr(nr > 0);
  family(r) = z(nr); parent(r) = orientation(job.ebsdPrior.rotations(r),job.csParent);
  pixelTwinId(r) = fm.twinId(sub2ind(size(fm.twinId),z(nr),fm.member(nr)));
else
  pixelTwinId(use) = pm(use) - 1;
end

fm.pixelMember = pm; fm.pixelParent = parent; fm.pixelFamily = family;
fm.pixelTwinId = pixelTwinId; fm.pixelInfo = info;
job.familyModel = fm;

end
