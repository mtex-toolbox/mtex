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

[job.grains, mergeId] = merge(job.grains, 'inclusions', job.isChild | job.isParent, ... 
  'host', job.isParent, varargin{:});
job.mergeId = mergeId(job.mergeId); %#ok<*PROPLC>
if ~isempty(job.familyId)
  job.familyId = accumarray(job.grains.id2ind(mergeId),job.familyId,[length(job.grains) 1],@max);
end

% votes and graph were of the grains before the merge
job.votes = [];
job.graph = [];

end