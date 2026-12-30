function [out,many] = sumAtNodes(M,N,r,isAdjoint)
% whether summing the series at M nodes is faster than the nfft of bandwidth N,
% and whether the adjoint is fastest by one pass over the nodes
%
% Description
% Compares the times in steps of the recursion. M nodes cost the steps of all
% orders that are multiples of the Z-axis symmetries r, or the window of the
% nfft or of the one pass. The last two have a lattice, which gains less from
% the threads than the nodes by about the root of their number. A lattice beyond
% the cache makes the nodes of the one pass slower. The steps take twice the time
% on Windows, where they do without AVX2.

% the shortcut for the many calls with few nodes
many = false;
out = (1+ispc)*M < 1e3;
if out, return; end

steps = (1+ispc) * (N+1)*(N+2)*(2*N+3)/6 * (2/prod(r) - 1/lcm(r(1),r(2))^2);
points = (N+1)^3/prod(r);
lattice = sqrt(nfftmex('get_num_threads'))*points;
t = [M*steps, 3.5e3*M + 1600*lattice];
if nargin > 3, t = [M*steps, 4.4e3*M + 660*lattice, (75+0.0135*points)*M + 1450*lattice]; end
if N > 3*getMTEXpref('maxSO3Bandwidth'), t(2:end) = inf; end

[~,way] = min(t);
out = way == 1;
many = way == 3;

end
