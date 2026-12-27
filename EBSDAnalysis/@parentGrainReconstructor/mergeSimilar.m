function job = mergeSimilar(job, varargin)
% merge neighboring grains with similar orientation
%
% After <parentGrainReconstructor.calcParentFromRegionEnergy.html calcParentFromRegionEnergy> neighbouring
% grains are similar when they belong to one family and to one member of its host, the labels
% |job.familyId| and |job.grains.twinId|, and they merge into the host and twin domains; the
% orientation of a domain is the mean of the orientations of its grains, weighted by their
% pixels. Otherwise, or with the option |threshold|, they are similar when their misorientation
% is below the threshold.
%
% With the option |minPixel| a merged grain of fewer pixels is noise, as in <EBSD.calcGrains.html calcGrains>:
% its child grains are removed from the job, their pixels become notIndexed, and the neighbouring
% grains grow over them before they are merged. A parent grain cut in two by a scratch so becomes
% one again. This draws the outlines of all grains anew and has to be the first merge.
%
% Syntax
%   job.mergeSimilar('threshold',5*degree)
%
%   % remove parent grains of fewer than 25 pixels
%   job.mergeSimilar('threshold',5*degree,'minPixel',25,'alpha',12)
%
%   job.calcParentFromRegionEnergy
%   job.mergeSimilar
%
% Input
%  job - @parentGrainReconstructor
%
% Output
%  job.grains  - merged grains
%  job.mergeId - job.grainsPrior
%  job.grainsPrior, job.ebsdPrior - with |minPixel| without the noise
%  job.grains.clusterSize - number of child grains
%  job.familyId, job.grains.twinId - of every merged grain
%
% Options
%  threshold - misorientation angle up to which grains are merged (default 5 degree)
%  minPixel  - minimum number of pixels of a merged grain (default 0)
%  alpha     - with |minPixel|, the distance in pixels the grains grow over the noise from each side (default 3.1)
%

minPixel = get_option(varargin,'minPixel',0); isUnmerged = length(job.grains) == length(job.grainsPrior);
varargin = delete_option(varargin,'minPixel',1);
assert(minPixel == 0 || isUnmerged,'The option minPixel has to be given with the first merge.');

[grains, mergeId] = mergeNeighbours(job,varargin{:});
isNoise = grains.numPixel(:) < minPixel & grains.isIndexed(:);
opt = delete_option(varargin,'threshold',1);
while any(isNoise)
  % the pixels of the grains that stay too small belong to no grain, their neighbours grow over them
  isNoise = isNoise(grains.id2ind(mergeId));
  label = job.ebsdPrior.grainId(:); in = label > 0;
  label(in) = label(in) .* ~isNoise(job.grainsPrior.id2ind(label(in)));
  old = redrawGrains(job,label,opt{:});
  if ~isempty(job.familyId), family = [0; job.familyId]; job.familyId = family(old+1); end

  [grains, mergeId] = mergeNeighbours(job,varargin{:});
  isNoise = grains.numPixel(:) < minPixel & grains.isIndexed(:);
end

family = job.familyId;
prior = job.grains;
job.grains = grains;

if ~isempty(family)
  % the largest constituent supplies both labels of the merged grain
  [~,order] = sort(prior.numPixel,'descend');
  [~,first] = unique(mergeId(order));
  job.familyId = family(order(first));
  job.grains.prop.twinId = prior.twinId(order(first));
end
job.mergeId = mergeId(job.mergeId); %#ok<*PROPLC>

% votes and graph were of the grains before the merge
job.votes = [];
job.graph = [];

% compute cluster size
clusterSize = accumarray(job.grains.id2ind(job.mergeId),1,[length(job.grains) 1]);
job.grains.prop.clusterSize = clusterSize;

end

function [grains, mergeId] = mergeNeighbours(job,varargin)
% the similar neighbours of job.grains merged

if ~isempty(job.familyId) && ~check_option(varargin,'threshold')

  % neighbours of one family on one member of its host
  family = job.familyId; twin = job.grains.twinId;
  gB = job.grains.boundary; id = job.grains.id2ind(max(gB.grainId,1));
  same = all(gB.grainId > 0,2) & family(id(:,1)) > 0 & ...
    family(id(:,1)) == family(id(:,2)) & twin(id(:,1)) == twin(id(:,2));
  [grains, mergeId] = merge(job.grains,gB(same),'calcMeanOrientation');

else
  [grains, mergeId] = merge(job.grains, 'threshold',5*degree, varargin{:});
end

end
