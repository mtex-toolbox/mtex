function job = calcEnergyReliability(job)
% reliability of the parent grains of calcParentFromRegionEnergy
%
% For every child grain the probability that its parent orientation is right up to a twin of its
% family, from a logistic model of three margins of the energies of
% <parentGrainReconstructor.calcParentFromRegionEnergy.html calcParentFromRegionEnergy>, fitted on simulated maps:
%
%  moveMargin     - rise of E1 when the child grain alone moves to its best neighbouring family, at
%                   most lambda times its boundary inside its family less its fidelity
%  boundaryMargin - lowest rise of E1 per boundary length when two neighbouring families the child
%                   grain borders join under the better host, refitted; Inf off the family boundaries
%  domainMargin   - rise of E2 when its domain, the connected child grains of its family on its
%                   member, takes its best other member
%
% Both E1 margins use the cap of E2 used to calibrate the logistic model.
%
% A possible twin lies on the host, in a connected set of child grains that prefers a twin and
% whose gain is 0.4 to 1 of the price of turning it to that twin; such grains are often twins put
% on the host. Whether a child grain is on the right member, host against twin, has no calibrated
% probability.
%
% Syntax
%   job.calcParentFromRegionEnergy('twin',CSL(3,job.csParent))
%   job.calcEnergyReliability
%   childGrains = job.grainsPrior(~isnan(job.grainsPrior.familyProbability));
%   plot(childGrains,childGrains.familyProbability)
%
% Input
%  job - @parentGrainReconstructor
%
% Output
%  job.grainsPrior.familyProbability - of every child grain, NaN for the other grains
%  job.grainsPrior.possibleTwin      - 1 for a possible twin, 0 otherwise, NaN for the other grains
%  job.grainsPrior.moveMargin, boundaryMargin, domainMargin - as above
%
% See also
% parentGrainReconstructor.calcParentFromRegionEnergy
%

S = job.familyModel;
assert(isstruct(S) && isfield(S,'k'), ...
  'calcEnergyReliability has to run after calcParentFromRegionEnergy, before calcTwinPixels.');
mg = S.model.margins(S.z,S.H,S.member,S.k);

% the margins as sign(x) log(1 + |x|), standardised, in the logistic model
x = [mg.move mg.boundary mg.domain]; x(isnan(x)) = 0; x = max(min(x,1e9),-1e9);
x = sign(x) .* log1p(abs(x));
b = [5.362341382804267 0.5897673056037817 0.8198942953791344 0.6997338921232417];
mu = [5.86067376338155 12.428745706213853 9.164429625128585];
sd = [0.7161145605702692 8.132134435128657 1.6488053802170695];
p = 1 ./ (1 + exp(-(b(1) + ((x - mu) ./ sd) * b(2:end).')));

v = {p,double(mg.possibleTwin),mg.move,mg.boundary,mg.domain};
names = {'familyProbability','possibleTwin','moveMargin','boundaryMargin','domainMargin'};
ind = job.grainsPrior.id2ind(S.model.id);
for n = 1:numel(names)
  y = nan(length(job.grainsPrior),1); y(ind) = v{n}; job.grainsPrior.prop.(names{n}) = y;
end

end
