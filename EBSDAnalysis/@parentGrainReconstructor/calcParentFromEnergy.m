function job = calcParentFromEnergy(job,varargin)
% parent orientations by minimising an energy of the child grains
%
% Every child grain is transformed to a parent orientation one of its variants of the OR predicts,
% such that an energy is small. There are two of them:
%
%  * |'neighbor'| (default) - the parent orientations of neighbouring grains agree. The energy is
%  the length of the boundaries between grains whose parent orientations differ,
%
%       E = sum_ij l_ij (1 - exp(-w(P_i,P_j)^2 / sigma^2))
%
%  see <parentGrainReconstructor.calcParentFromConsensus.html calcParentFromConsensus>.
%
%  * |'region'| - the child grains of a region fit one host orientation or a twin of it. The energy
%  is the misfit d_i to the host plus the length L of the boundaries between the regions,
%
%       E = sum_i a_i f(d_i) + lambda L
%
% With a twin on a square or hexagonal grid the choice between host and twin is then refined pixel
% by pixel. <parentGrainReconstructor.calcParentEBSD.html calcParentEBSD> returns these pixel
% parents, job.grains keep one parent orientation per grain.
%
% A measured parent grain without a neighbouring parent grain that no neighbouring child grain fits
% within 5 degree under the OR, directly or as a twin, is taken as misindexed: it becomes notIndexed
% in job.grains and in the parent map.
%
% Syntax
%
%   % the agreement of neighbouring grains
%   job.calcParentFromEnergy
%
%   % with annealing twins of austenite, host or twin per pixel
%   job.calcParentFromEnergy('twin',CSL(3,job.csParent))
%   parentEBSD = job.calcParentEBSD
%
%   % regions with one host orientation each
%   job.calcParentFromEnergy('region','twin',CSL(3,job.csParent))
%
%   % refit the OR on the reconstruction and repeat it
%   job.calcParentFromEnergy('twin',CSL(3,job.csParent),'noPixel')
%   job.calcParent2Child
%   job.revert
%   job.calcParentFromEnergy('twin',CSL(3,job.csParent))
%
% Input
%  job - @parentGrainReconstructor
%
% Output
%  job.grains - the child grains transformed to parent grains
%
% Options
%  twin     - the twin as a mis@orientation of the parent (default none)
%  retained - whether the parent grains of the map take part (default true)
%
% Flags
%  neighbor - agreement of neighbouring grains (default), options of calcParentFromConsensus
%  region   - regions with one host, options of private/calcParentFromRegions
%  noPixel  - one parent orientation per child grain, no pixel step
%
% See also
% parentGrainReconstructor.calcParentFromConsensus parentGrainReconstructor.calcParent2Child
% parentGrainReconstructor.calcEnergyReliability parentGrainReconstructor.calcParentFromVote
%

twin = get_option(varargin,'twin',[]);
varargin = delete_option(varargin,'pixel');
if ~isempty(twin) && any(length(job.ebsdPrior.unitCell) == [4 6]) && ~check_option(varargin,'noPixel')
  varargin = [varargin,'pixel'];
end

if check_option(varargin,'region')
  job = calcParentFromRegions(job,varargin{:});
else
  job = calcParentFromConsensus(job,varargin{:});
  job.familyTwin = twin;
end

end
