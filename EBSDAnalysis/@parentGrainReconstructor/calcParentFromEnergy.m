function job = calcParentFromEnergy(job,varargin)
% parent grains modulo twinning by minimising an energy of the child grains
%
% Partitions the child grains into families, connected regions with one host orientation each,
% by minimising
%
%   E1 = sum_i a_i f_k(d_i) + lambda L
%
% where a_i is the area of child grain i in pixels, d_i its misfit to the nearest of the host of
% its family and the four Sigma3 twins of the host, L the length of the boundary between
% families in units of the EBSD step, measured on job.grains as given, so smooth the grains first,
% and
%
%   f_k(d) = min((max(d - freeZone k,0) / (2 degree k))^2, ((cap - freeZone) / 2 degree)^2)
%
% The scale k is the area weighted median misfit, over 1.6 degree, of the child grains of the
% parents holding three packets or more. Starting at k = 1 it is measured at the minimum and the
% energy minimised again, from the hosts proposed in the first pass, until k moves by less than
% 0.03, at most four times. Nothing is
% transformed, <parentGrainReconstructor.calcTwinsFromEnergy.html calcTwinsFromEnergy> separates
% host and twins and merges the child grains.
%
% Syntax
%   job.calcParentFromEnergy
%
%   job.calcParentFromEnergy('boundaryCost',8,'scale',1)
%
% Input
%  job - @parentGrainReconstructor
%
% Output
%  job.familyId    - family of every child grain of job.grains, 0 for the other grains
%  job.familyHost  - host @orientation of every family
%  job.familyScale - the scale k
%
% Options
%  freeZone     - misfit that costs nothing (default 2 degree)
%  cap          - misfit from which the cost is constant (default 5 degree)
%  boundaryCost - lambda (default 8)
%  scale        - fixes k (default measured on the map)
%
% See also
% parentGrainReconstructor.calcTwinsFromEnergy
%

model = energyModel(job,varargin{:});
start = (1:numel(model.a)).';

% one counter for all passes: the first pass fills half of it, every further pass an eighth
pC = progressCounter(1000,'caption',' minimising the energy of the families: ',varargin{:});
lo = [0 500 625 750 875]; w = [500 125 125 125 124];

k = get_option(varargin,'scale',1);
[z,H,props] = minimizeFamilies(model,k,start,[],@(x) pC.show(lo(1) + w(1)*x));

% measure k at the minimum and minimise again until k settles
while ~check_option(varargin,'scale') && numel(k) < 5 && ...
    (numel(k) < 3 || abs(k(end) - k(end-1)) >= 0.03)
  k(end+1) = model.scale(z,H); %#ok<AGROW>
  p = numel(k);
  [z,H] = minimizeFamilies(model,k(end),start,props,@(x) pC.show(lo(p) + w(p)*x));
end
pC.show(1000);

job.familyId = zeros(length(job.grains),1);
job.familyId(job.isChild) = z;
job.familyHost = H;
job.familyScale = k(end);

end
