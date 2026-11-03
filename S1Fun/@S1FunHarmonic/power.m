function sF = power(sF1,sF2,varargin)
% pointwise power of a function on the circle
%
% Syntax
%
%   sF = sF1.^a     % the function to the power a
%   sF = a.^sF1     % a to the power of the function
%   sF = sF1.^sF2   % pointwise power of two functions
%
% Input
%  sF1, sF2 - @S1FunHarmonic
%  a        - double
%
% Output
%  sF - @S1FunHarmonic
%

if isnumeric(sF1)
  f = @(v) sF1 .^ eval(sF2, v);
elseif isnumeric(sF2)
  f = @(v) eval(sF1, v) .^ sF2;
else
  f = @(v) eval(sF1, v) .^ eval(sF2, v);
end

% an integer power of sF1 has sF2 times its bandwidth, the others none
if isnumeric(sF2) && isscalar(sF2) && sF2 >= 0 && sF2 == round(sF2)
  bw = min(sF1.bandwidth * sF2, getMTEXpref('maxS1Bandwidth'));
else
  bw = getMTEXpref('maxS1Bandwidth');
end
sF = S1FunHarmonic.quadrature(f,'bandwidth',get_option(varargin,'bandwidth',bw));

end
