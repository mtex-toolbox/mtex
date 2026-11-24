function job = mergeDomains(job)
% merge the transformed child grains into host and twin domains
%
% Neighbouring grains are merged when they belong to one family and to one member of its host, by
% the labels |job.familyId| and |job.grains.twinId| of
% <parentGrainReconstructor.calcTwinsFromEnergy.html calcTwinsFromEnergy>. The orientation of a
% domain is the mean of the orientations of its grains, weighted by their pixels.
%
% Syntax
%   job.calcTwinsFromEnergy
%   job.mergeDomains
%
% Input
%  job - @parentGrainReconstructor
%
% Output
%  job.grains   - the host and twin domains
%  job.mergeId  - connects job.grainsPrior -> job.grains
%  job.familyId - family of every domain, 0 for the grains outside the families
%  job.grains.twinId - member of every domain, see calcTwinsFromEnergy
%

family = job.familyId; twin = job.grains.twinId;
gB = job.grains.boundary; id = job.grains.id2ind(max(gB.grainId,1));
same = all(gB.grainId > 0,2) & family(id(:,1)) > 0 & ...
  family(id(:,1)) == family(id(:,2)) & twin(id(:,1)) == twin(id(:,2));
[job.grains, mergeId] = merge(job.grains,gB(same),'calcMeanOrientation');

ind = job.grains.id2ind(mergeId);
job.familyId = accumarray(ind,family,[length(job.grains) 1],@max);
job.grains.prop.twinId = accumarray(ind,twin,[length(job.grains) 1],@max);
job.mergeId = mergeId(job.mergeId);

% votes and graph were of the grains before the merge
job.votes = [];
job.graph = [];

end
