function out = sumAtNodes(M,N,isAdjoint)
% whether summing the series at M nodes is faster than the nfft of bandwidth N,
% or for the adjoint than spreading the nodes onto a lattice in one pass
%
% Description
% In units of one step of the sum, M nodes cost M*N^2 against M*1e4 for the
% window of the nfft and 5e3*N^2 for its FFT, or M*650 and 1e4*N^2 for one pass.
% The sums and the pass use all threads and AVX2 on Linux only.

p = 1; c = [1e4 5e3];
if ismac || ispc, p = 3*maxNumCompThreads; elseif nargin > 2, c = [650 1e4]; end

% the shortcut for the many calls with few nodes
out = p*M < 1e3;
if out, return; end

out = M*(p*N^2-c(1)) < c(2)*N^2 || N > 3*getMTEXpref('maxS2Bandwidth');

end
