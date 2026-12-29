function [out,many] = sumAtNodes(M,N,r)
% whether summing the series at M nodes is faster than the nfft of bandwidth N,
% and whether M is so large that the adjoint is faster by one pass over the nodes
%
% Description
% In units of one step of the recursion, M nodes cost the steps of all orders
% that are multiples of the Z-axis symmetries r against 3.5e3 steps per node for
% the window of the nfft and 1.8e3 per point of its lattice 4(N+1)^3/prod(r).
% One pass takes 200 steps per node, but its lattices are many. The sums and the
% pass use all threads and AVX2 on Linux only.

p = 1;
if ismac || ispc, p = 3*maxNumCompThreads; end

% the shortcut for the many calls with few nodes
many = false;
out = p*M < 1e3;
if out, return; end

steps = (N+1)*(N+2)*(2*N+3)/6 * (2/prod(r) - 1/lcm(r(1),r(2))^2);
out = M*(p*steps-3.5e3) < 7e3*(N+1)^3/prod(r) || N > 3*getMTEXpref('maxSO3Bandwidth');
many = p == 1 && M > 10*(N+1)^3/prod(r) && M*(steps-200) > 5e6;

end
