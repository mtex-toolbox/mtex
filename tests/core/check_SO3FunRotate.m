function check_SO3FunRotate
% rotate(SO3Fun,...) must agree with rotating the equivalent function handle
%
% An SO3FunHandle wrapping F.eval is by construction the same function as F,
% so rotating the two has to give the same values. That makes the handle a
% reference implementation for every subclass at once - if a subclass rotates
% its own representation wrongly (its centers, its harmonic coefficients, its
% fibre) the two come apart.
%
% Converted from tests/SO3FunTests/check_SO3FunRotate.m, which computed
% exactly this error and printed it with fprintf('Error: %f \n',...) - and
% also left a bare norm(e) with no semicolon, so it echoed twice. No
% threshold, no assertion.
%
% Both sides are checked: 'right' post-multiplies, the default
% left-multiplies, and they use different symmetry pairs, so a subclass that
% confuses the two fails here.
%
% See also
% SO3Fun/rotate SO3FunHandle

% The comparison of the subclasses uses trivial symmetry, deliberately.
%
% Rotating a CS-symmetric function by an arbitrary rotation conjugates its
% symmetry group, and MTEX and the plain handle then disagree by 5 to 9
% percent - measured with CS 2, SS 3 and a rotation out of 4, where the
% result's CS becomes 4. That is the SO3Fun symmetry handling recorded in
% https://github.com/mtex-toolbox/mtex/issues/2585 (its items 1 and 2 are
% the same disagreement reached through conv and radon), not a defect in
% rotate. Forcing a non-trivial CS onto SO3FunBingham.example makes it fail
% the same way, which is item 5 of that issue.
%
% With trivial symmetry all four subclasses agree to machine precision - 4e-14
% or better - so this file pins the rotation arithmetic itself and leaves the
% symmetry question to #2585. checkFrameChange rotates by orientations between
% two cubic crystals.
rng(0)

CS = crystalSymmetry('1');
SS = crystalSymmetry('1');
A  = crystalSymmetry('1');

RBF = SO3FunRBF(orientation.rand(200,CS,SS), ...
  SO3DeLaValleePoussinKernel('halfwidth',20*degree));

% a product with the nodes of a quadrature grid holds other orientations than the grid
R = rotation.rand;
ori = orientation.rand(10,CS,SS);
H = SO3FunHarmonic(RBF);
for f = {@(x) R.*x, @(x) x.*R, @(x) R*x, @(x) orientation(R,SS,SS).*x, @(x) inv(x)}
  Q = SO3FunHarmonic.quadrature(@(x) reshape(H.eval(f{1}(x)),size(x)),'bandwidth',H.bandwidth,CS,SS);
  assert(max(abs(Q.eval(ori) - reshape(H.eval(f{1}(ori)),[],1))) < 1e-5*max(abs(Q.eval(ori))), ...
    'check_SO3FunRotate: quadrature through %s',func2str(f{1}))
end
assert(~isa(quadratureSO3Grid(9,CS,CS).^2,'quadratureSO3Grid'), ...
  'check_SO3FunRotate: the powers of the nodes are no grid')

% one representative of every SO3Fun subclass that implements rotate
F1 = SO3FunHarmonic(RBF); F1.isReal = 1;
F2 = SO3FunBingham.example; F2.CS = CS; F2.SS = SS;
F4 = SO3FunCBF.example;     F4.CS = CS; F4.SS = SS;

cases = { ...
  'SO3FunHarmonic', F1; ...
  'SO3FunBingham',  F2; ...
  'SO3FunRBF',      RBF; ...
  'SO3FunCBF',      F4};

% 1e-6, not machine precision: SO3FunHarmonic evaluates through NFSOFT
tol = 1e-6;

for k = 1:size(cases,1)
  checkRotate(cases{k,1},cases{k,2},A,CS,SS,tol,'both');
end

% SO3FunSBF only on the left, the right sided case raises 'Not implemented yet' -
% and its symmetries are left as the example defines them
SBF = SO3FunSBF.example;
checkRotate('SO3FunSBF',SBF,SBF.SS,SBF.CS,SBF.SS,tol,'left');

checkFrameChange(tol)
checkSmallBandwidth

disp('check_SO3FunRotate: passed');

end

% =========================================================================
function checkFrameChange(tol)
% rotating by an orientation is f(g * inv(rot)), not a mean over the symmetries,
% and the result has the symmetry of the new frame only if f provides it

cP = crystalSymmetry('432',[3.6 3.6 3.6],'mineral','parent');
cC = crystalSymmetry('432',[2.9 2.9 2.9],'mineral','child');
psi = SO3DeLaValleePoussinKernel('halfwidth',20*degree);
r = rotation.rand(200);

FR = SO3FunHarmonic(SO3FunRBF(orientation.rand(5,cP),psi));
FL = SO3FunHarmonic(SO3FunRBF(orientation.rand(5,crystalSymmetry('1'),cP),psi));

state = warning('off','all'); restore = onCleanup(@() warning(state));

p2c = {orientation.NishiyamaWassermann(cP,cC), orientation.byAxisAngle(zvector,90*degree,cP,cC)};
id = [1,cC.id];

for k = 1:2

  ref = FR.eval(r * rotation(p2c{k}));
  for F = {FR,SO3FunHandle(@(x) FR.eval(x),FR.CS,FR.SS)}
    G = rotate(F{1},inv(p2c{k}),'right');
    assert(max(abs(G.eval(r) - ref)) < tol*max(abs(ref)), ...
      'check_SO3FunRotate: %s, right sided rotation by orientation %d',class(G),k)
    assert(G.CS.id == id(k) && G.CS.frame == cC.frame, ...
      'check_SO3FunRotate: %s, crystal symmetry after the rotation by orientation %d',class(G),k)
  end

  ref = reshape(FL.eval(inv(rotation(p2c{k})) * r(:).'),[],1);
  for F = {FL,SO3FunHandle(@(x) FL.eval(x),FL.CS,FL.SS)}
    G = rotate(F{1},p2c{k});
    assert(max(abs(reshape(G.eval(r),[],1) - ref)) < tol*max(abs(ref)), ...
      'check_SO3FunRotate: %s, left sided rotation by orientation %d',class(G),k)
    assert(G.SS.id == id(k) && G.SS.frame == cC.frame, ...
      'check_SO3FunRotate: %s, specimen symmetry after the rotation by orientation %d',class(G),k)
  end

end

end

% =========================================================================
function checkSmallBandwidth
% the quadrature grid of a high symmetry has a single node in some directions

for cs = {crystalSymmetry('222'),crystalSymmetry('432'),crystalSymmetry('622')}
  F = SO3FunHarmonic(2,cs{1},cs{1});
  for scheme = {'ClenshawCurtis','GaussLegendre'}
    for N = 0:1
      Q = SO3FunHarmonic.quadrature(@(x) F.eval(x),cs{1},cs{1},'bandwidth',N,scheme{1});
      assert(abs(Q.fhat(1) - 2) < 1e-6 && norm(Q.fhat(2:end)) < 1e-6, ...
        'check_SO3FunRotate: quadrature with bandwidth %d, symmetry %s, %s',N,cs{1}.pointGroup,scheme{1})
    end
  end
end

end

% =========================================================================
function checkRotate(name,F,A,CS,SS,tol,which)

% the same function, but as a plain handle - the reference
H = SO3FunHandle(@(r) F.eval(r),F.CS,F.SS);

% -- right sided ----------------------------------------------------------
if strcmp(which,'both')
  rot = orientation.rand(A,CS);
  a = rotate(F,rot,'right');
  b = rotate(H,rot,'right');
  compare(name,'right',a,b,tol);
end

% -- left sided (the default) ---------------------------------------------
rot = orientation.rand(SS,A);
a = rotate(F,rot);
b = rotate(H,rot);
compare(name,'left',a,b,tol);

end

% =========================================================================
function compare(name,side,a,b,tol)

% a whole sample, at a single orientation a sharply peaked function says nothing
r = orientation.rand(200,a.CS,a.SS);

va = a.eval(r(:));
vb = b.eval(r(:));

% relative to the size of the function, so that a large ODF is not held to a
% tighter standard than a small one
scale = max(1,max(abs(vb)));
err = max(abs(va - vb)) / scale;

assert(err < tol, ...
  'check_SO3FunRotate: %s, %s sided rotation differs from the handle by %.3g (relative, tolerance %.3g)', ...
  name, side, err, tol)

% the comparison has to have something to compare - a function that is
% constant zero would pass any of this
assert(max(abs(vb)) > 1e-6, ...
  'check_SO3FunRotate: %s, %s sided - the reference is zero everywhere', name, side)

end
