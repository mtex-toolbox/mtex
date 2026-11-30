function job = mergeInclusions(job, varargin)
% merge inclusions into grains 
%
% Syntax
%   job.mergeInclusions
%
% Input
%  job - @parentGrainReconstructor
%
% Output
%  job.grains - reconstructed parent grains
%  job.mergeId - 
%
% Options
%  maxSize - maximum pixel size of an inclusion to be merged
%

prior = job.grains;
[job.grains, mergeId] = merge(job.grains, 'inclusions', job.isChild | job.isParent, ... 
  'host', job.isParent, varargin{:});
job.mergeId = mergeId(job.mergeId); %#ok<*PROPLC>
if ~isempty(job.familyId)
  % inherit both labels from the host used by merge for the orientation
  [~,order] = sort(prior.boundarySize,'descend');
  [~,first] = unique(mergeId(order));
  job.familyId = job.familyId(order(first));
  job.grains.prop.twinId = prior.twinId(order(first));
end

% votes and graph were of the grains before the merge
job.votes = [];
job.graph = [];

end