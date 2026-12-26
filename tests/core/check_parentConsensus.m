function check_parentConsensus
% calcParentFromNeighborEnergy on a synthetic map with known parents: three fcc parent grains, one of them with a
% Sigma3 twin lamella along the trace of its twin plane, every parent tiled by blocks of its K-S variants with
% 1 degree scatter. The parents are recovered up to the choice between a host and its twin, nearly all of
% them exactly, with and without the flag variant and the option twin, and whatever the order of the grains.
% A misindexed speck of the parent phase becomes notIndexed under both energies and their pixel step.
% A child grain across the twin boundary is cut along it, and the job agrees with its parent map.
%
% Takes about 2 s.

csP = crystalSymmetry('m-3m',[3.6 3.6 3.6],'mineral','fcc');
csC = crystalSymmetry('m-3m',[2.87 2.87 2.87],'mineral','bcc');
p2c = orientation.KurdjumovSachs(csP,csC);
twin = orientation.byAxisAngle(Miller(1,1,1,csP),60*degree,csP,csP);

% parent 1 has its (111) normal in the y-z plane, 60 degree from z: the trace of the twin plane runs along x
rng(1); blk = 4; nb = 12; n = nb*blk;
A = orientation(rotation.map(vector3d(Miller(1,1,1,csP)),vector3d(0,sin(60*degree),cos(60*degree))),csP);
parents = [A, A .* twin, orientation.rand(2,csP).'];
[bx,by] = ndgrid(1:nb,1:nb);
pId = 3 + (by > nb/2); pId(bx <= nb/2) = 1; pId(bx <= nb/2 & by > 4 & by <= 8) = 2;

% a block of blk x blk pixels per variant
child = variants(p2c,parents(pId(:)),randi(24,nb^2,1));
child = child(:) .* orientation.byAxisAngle(vector3d.rand(nb^2,1),1*degree,csC,csC);
blockId = kron(reshape(1:nb^2,nb,nb),ones(blk));
ebsd = EBSDsquare([],rotation(child(blockId)),3*ones(n),[0 1 2],{'notIndexed',csP,csC},'dxy',[1 1]);
[grains,ebsd] = calcGrains(ebsd,'angle',3*degree);
truth = parents(accumarray(ebsd.grainId(:),pId(blockId(:)),[],@mode)); [~,k] = sort(grains.id); area = grains.numPixel(k);

tol = 2.5*degree; ref = [];
for opt = {{},{'variant'},{'twin',twin},{'twin',twin,'variant'}}
  for shuffled = [false true]
    g = grains; if shuffled, g = grains(randperm(length(grains))); end
    job = parentGrainReconstructor(ebsd,g,p2c); job.reportFit = false;
    job.calcParentFromNeighborEnergy(opt{1}{:});
    [~,k] = sort(job.grains.id); assert(all(job.grains.phaseId == job.parentPhaseId),'a child grain is left');
    P = orientation(quaternion(job.grains.prop.meanRotation(k)),csP); P = P(:);
    m = inv(P) .* truth(:); right = angle(m) < tol;
    assert(all(right | angle(m,twin) < tol),'%s: a parent that is neither the true one nor its twin',strjoin(string(cellfun(@class,opt{1},'UniformOutput',false))));
    assert(sum(area(right)) > 0.9*sum(area),'%s: %.0f %% of the area on the true parent',strjoin(string(cellfun(@class,opt{1},'UniformOutput',false))),100*sum(area(right))/sum(area));
    % the order of the grains does not enter
    if shuffled, assert(max(angle(P,ref)) < 1e-6,'the result depends on the order of the grains'); else, ref = P; end
  end
end

checkMisindexed(ebsd,A,p2c,twin)

% two blocks on both sides of the twin boundary on one variant that host and twin share
[d,k] = min(min(angle_outer(variants(p2c,A),variants(p2c,A .* twin)),[],2)); assert(d < 0.1*degree)
V = variants(p2c,A); px = kron(sparse([3 3],[4 5],1,nb,nb),ones(blk)) > 0; ebsd.rotations(px) = rotation(V(k));
checkCut(ebsd,px,reshape(parents(kron(pId,ones(blk))),n,n),p2c,twin)

end

function checkCut(ebsd,px,truth,p2c,twin)
% the child grain on the pixels px is cut between host and twin

[grains,ebsd] = calcGrains(ebsd,'angle',3*degree); assert(isscalar(unique(ebsd.grainId(px))));
for energy = {'calcParentFromNeighborEnergy','calcParentFromRegionEnergy'}
  job = parentGrainReconstructor(ebsd,grains,p2c); job.reportFit = false;
  job.(energy{1})('twin',twin,'silent'); job.calcTwinPixels; job.calcVariants; e = job.ebsd; id = e.grainId(px);
  assert(numel(unique(id)) == 2,'%s: the child grain is cut in two',energy{1});
  assert(max(angle(e(px).orientations,job.grains(id).meanOrientation)) < 1e-3*degree,'%s: parents of the grains and of the map',energy{1});
  assert(mean(angle(e(px).orientations,reshape(truth(px),[],1)) < 2.5*degree) > 0.7,'%s: host and twin on their side',energy{1});
  assert(isequal(job.variantId(id),e.prop.variantId(px)),'%s: variants of the grains and of the map',energy{1});
end

end

function checkMisindexed(ebsd,A,p2c,twin)
% of three specks of parent phase inside parent 1 the one that fits no child becomes notIndexed

px = [2 3; 10 11; 18 19] + 48*[1; 1; 1]; rot = [A .* orientation.byAxisAngle(vector3d(1,2,3),25*degree,A.CS,A.CS), A, A .* twin];
for k = 1:3, ebsd.rotations(px(k,:)) = rotation(rot(k)); ebsd.phaseId(px(k,:)) = 2; end
[grains,ebsd] = calcGrains(ebsd,'angle',3*degree);
for energy = {'calcParentFromNeighborEnergy','calcParentFromRegionEnergy'}
  job = parentGrainReconstructor(ebsd,grains,p2c); job.reportFit = false;
  job.(energy{1})('twin',twin,'silent'); job.calcTwinPixels; parentEBSD = job.ebsd;
  assert(isequal(reshape(parentEBSD.phaseId(px),3,2),[1 1; 2 2; 2 2]),'%s: misindexed parent grains',energy{1});
  job.revert; assert(isequal(job.grains.phaseId,job.grainsPrior.phaseId),'%s: revert restores the misindexed grains',energy{1});
end

end
