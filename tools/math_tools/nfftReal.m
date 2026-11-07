function r = nfftReal
% whether rnfftmex, the nfft of real valued functions, is available
%
% Description
% Real valued functions take rnfftmex, which transforms the half spectrum on
% a real lattice. Without it they take the complex nfftmex. The answer is
% kept for the session.
%
% Syntax
%   r = nfftReal
%
% Output
%  r - true if rnfftmex is available
%

persistent isR
if isempty(isR), isR = exist('rnfftmex','file') == 3; end
r = isR;

end
