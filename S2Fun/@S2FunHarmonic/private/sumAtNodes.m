function out = sumAtNodes(M,N)
% whether summing the series at M nodes is faster than the nfft of bandwidth N
%
% Description
% In units of one step of the sum, M nodes cost M*N^2 against M*1e4 for the
% window of the nfft and 5e3*N^2 for its FFT. The sums use all threads
% and AVX2 on Linux only.

p = 1;
if ismac || ispc, p = 3*maxNumCompThreads; end

% the shortcut for the many calls with few nodes
out = p*M < 1e3;
if out, return; end

out = M*(p*N^2-1e4) < 5e3*N^2 || N > 3*getMTEXpref('maxS2Bandwidth');

end
