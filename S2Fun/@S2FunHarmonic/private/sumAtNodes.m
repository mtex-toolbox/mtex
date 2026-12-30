function out = sumAtNodes(M,N,isAdjoint)
% whether summing the series at M nodes is faster than the nfft of bandwidth N,
% or for the adjoint than spreading the nodes onto a lattice in one pass
%
% Description
% In units of a quarter step of the sum, which p threads share, a node costs
% N^2+12*N against c(1) for the window. The FFTs hardly gain from threads and
% cost p*(c(2)*N^2+c(3)), the sum over the rings costs 1.5*N^3.

% the shortcut for the many calls with few nodes
out = M < 1e3;
if out, return; end

p = nfftmex('get_num_threads');
c = [4500+400*p 1500 1.3e7];
if nargin > 2, c = [750 900 3e6]; end

out = M*(N^2+12*N-c(1)) < p*(c(2)*N^2+c(3)) + 1.5*N^3 || N > 3*getMTEXpref('maxS2Bandwidth');

end
