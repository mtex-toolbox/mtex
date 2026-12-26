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
% Syntax
%   job.mergeSimilar('threshold',5*degree)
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
%  job.grains.clusterSize - number of child grains
%  job.familyId, job.grains.twinId - of every merged grain
%
% Options
%  threshold - misorientation angle up to which grains are merged (default 5 degree)
%

family = job.familyId;
prior = job.grains;
if ~isempty(family) && ~check_option(varargin,'threshold')

  % neighbours of one family on one member of its host
  twin = job.grains.twinId;
  gB = job.grains.boundary; id = job.grains.id2ind(max(gB.grainId,1));
  same = all(gB.grainId > 0,2) & family(id(:,1)) > 0 & ...
    family(id(:,1)) == family(id(:,2)) & twin(id(:,1)) == twin(id(:,2));
  [job.grains, mergeId] = merge(job.grains,gB(same),'calcMeanOrientation');

else
  [job.grains, mergeId] = merge(job.grains, 'threshold',5*degree, varargin{:});
end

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
