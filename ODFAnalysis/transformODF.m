function odfC = transformODF(odfP,p2c,varargin)
% transformation texture
%
% Description
% The child ODF at a child orientation is the mean of the parent ODF over all
% parent orientations it can originate from. A variant selection weights each
% of them by the chance of the variant that leads to the child orientation,
% relative to equal chances.
%
% A selection function |w| lives on the parent orientations without crystal
% symmetry. The parent |g| forms its variants |g * inv(q) * inv(p2c)|, |q|
% running through the parent symmetry, with the chances |w(g * inv(q))|
% divided by their sum over all |q|. A function |w| with the symmetry of the
% parent gives all variants equal chances.
%
% Syntax
%   odfC = transformODF(odfP,p2c)
%
%   % the chances of the variants as a function of the parent orientation
%   vSel = SO3FunHandle(@(ori) exp(dot(ori * vector3d.X,vector3d.Z,'noSymmetry').^2))
%   odfC = transformODF(odfP,p2c,'variantSelection',vSel)
%
%   % one weight for each variant
%   odfC = transformODF(odfP,p2c,'variantSelection',weights)
%
%   % only variant 3 is considered
%   odfC = transformODF(odfP,p2c,'variantSelection',3)
%
% Input
%  odfP - parent ODF @SO3Fun
%  p2c  - parent to child orientation relationship
%
% Options
%  variantSelection - @SO3Fun, weights or the number of a variant, numbered as in <orientation.variants.html |variants|>
%  bandwidth        - harmonic degree of the child ODF
%
% Output
%  odfC - child ODF @SO3FunHarmonic
%
% See also
% orientation/variants calcVariantId

if nargin > 2 && ~ischar(varargin{1})
  vSel = varargin{1};
else
  vSel = get_option(varargin,'variantSelection');
end

% a selection is not band limited
bw = odfP.bandwidth;
if ~isempty(vSel), bw = max(bw,getMTEXpref('maxSO3Bandwidth')); end
bw = get_option(varargin,'bandwidth',bw);

if isnumeric(vSel) && ~isempty(vSel)
  nV = length(variants(p2c));
  if isscalar(vSel), vSel = (1:nV) == vSel; end
  assert(length(vSel) == nV && any(vSel),'Give one weight for each of the %d variants or the number of one variant.',nV);
end

if isempty(vSel)
  odfC = SO3FunHarmonic(odfP,'bandwidth',bw);
else
  % neither the selection nor the product is invariant under the symmetries
  odfC = SO3FunHarmonic.quadrature(@(ori) weightedODF(ori,odfP,p2c,vSel), ...
    stripSym(p2c.CS),stripSym(odfP.SS),'bandwidth',bw);
end

% the mean over all parents a child orientation can originate from
odfC.CS = stripSym(odfC.CS);
odfC = rotate(odfC,rotation(inv(p2c)),'right');
odfC = SO3FunHarmonic(odfC.fhat,p2c.SS,odfC.SS,'bandwidth',bw);

end

function val = weightedODF(ori,odf,p2c,vSel)
% parent ODF times the chance of variant ori * inv(p2c) relative to equal chances

ori = orientation(rotation(ori),p2c.CS,odf.SS);

if isa(vSel,'SO3Fun')
  rot = p2c.CS.properGroup.rot; vMean = 0;
  for k = 1:length(rot), vMean = vMean + vSel.eval(ori * rot(k)) / length(rot); end
  w = vSel.eval(ori) ./ vMean;
else
  w = reshape(vSel(calcVariantId(ori,ori * inv(p2c),p2c)),size(ori)) / mean(vSel); %#ok<MINV>
end

val = odf.eval(ori) .* w;

end
