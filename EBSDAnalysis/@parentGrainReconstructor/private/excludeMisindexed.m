function excludeMisindexed(job,twin)
% measured parent grains that fit none of their neighbours become notIndexed
%
% A measured parent grain is taken as misindexed where it has no neighbouring parent grain and no
% neighbouring child grain has a candidate parent orientation within 5 degree of its orientation or
% of a twin of it. Only job.grains changes, so that job.revert restores the grain.
%
% Input
%  job  - @parentGrainReconstructor
%  twin - the twin as a mis@orientation of the parent, may be empty
%

n = length(job.grains); isP = job.isParent;
% parent grains that hold no transformed child grain
open = isP & accumarray(job.mergeId(job.grainsPrior.phaseId == job.childPhaseId),1,[n 1]) == 0;

pairs = job.grains.id2ind(neighbors(job.grains)); pairs = [pairs; fliplr(pairs)];
open(pairs(isP(pairs(:,2)),1)) = false;

pairs = pairs(open(pairs(:,1)) & job.isChild(pairs(:,2)),:);
if ~isempty(pairs)
  cand = variants(job.p2c,job.grains(pairs(:,2)).meanOrientation,'parent');
  mori = inv(cand) .* repmat(reshape(job.grains(pairs(:,1)).meanOrientation,[],1),1,size(cand,2));
  fit = min(angle(mori),[],2);
  for t = 1:length(twin), fit = min(fit,min(angle(mori,twin(t)),[],2)); end
  open(pairs(fit < 5*degree,1)) = false;
end
if ~any(open), return; end

job.grains.phaseId(open) = find(~[job.grains.CSList.isIndexed],1);
job.grains = job.grains.update;

end
