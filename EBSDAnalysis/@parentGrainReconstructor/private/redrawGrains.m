function [old,px] = redrawGrains(job,label,varargin)
% the child grains of an unmerged job drawn anew from a label for every pixel, 0 for no grain
%
% Every new grain inherits all properties of the grain it is from.
%
% Input
%  label - id of the new grain for every pixel of job.ebsdPrior, within one grain of job.grainsPrior
%
% Output
%  old - index of the former grain of every new grain, 0 for a notIndexed pocket the new outlines leave open
%  px  - one of its pixels, a measured one if it has any

ebsd = job.ebsdPrior; was = zeros(length(ebsd),1); in = ebsd.grainId(:) > 0;
was(in) = job.grainsPrior.id2ind(ebsd.grainId(in)); was(label == 0) = 0;
isMeasured = label(:) > 0 & ~isnan(ebsd.rotations(:));

ebsd.grainId = reshape(label,size(ebsd));
[pieces,ebsd] = calcGrains(ebsd,'grainId',varargin{:});

px = find(ebsd.grainId(:) > 0); [~,o] = sort(isMeasured(px),'descend'); px = px(o);
[~,first] = unique(ebsd.grainId(px)); px = px(first); old = was(px); has = old > 0;

grains = inherit(pieces,job.grains,old);
grains.phaseId(has) = job.grains.phaseId(old(has));
grains.prop.meanRotation(has) = job.grains.prop.meanRotation(old(has));

job.ebsdPrior = ebsd; job.grainsPrior = inherit(pieces,job.grainsPrior,old); job.grains = grains.update;
job.mergeId = (1:length(grains)).';

% votes, graph and model were of the former grains
job.votes = []; job.graph = []; job.familyModel = [];

end

function grains = inherit(grains,from,ind)
% every property the pieces do not have themselves from the grain they are cut from
for fn = setdiff(fieldnames(from.prop),fieldnames(grains.prop)).'
  p = from.prop.(fn{1})(max(ind,1),:); if isfloat(p), p(ind == 0,:) = nan; end
  grains.prop.(fn{1}) = p;
end
end
