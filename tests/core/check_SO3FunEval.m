function check_SO3FunEval
% SO3FunBingham and SO3FunCBF agree with the function they represent
%
% A function on SO(3) depends on the proper part of its symmetries only, and a
% fibre function of several components is the sum of its components. Both hold for
% every way to access the function: eval, calcFourier and discreteSample.
%
% See also
% SO3FunBingham SO3FunCBF check_SO3FunRotate

rng(0)
checkImproper
checkComponents

disp('check_SO3FunEval: passed');

end

% =========================================================================
function checkImproper
% a Bingham function with an improper group is the one with the proper group

r = rotation.rand(100);
q = rotation.rand * quaternion([1 0 0 0],[0 1 0 0],[0 0 1 0],[0 0 0 1]);
c1 = crystalSymmetry('1');

for pg = {'m-3m','-43m','mm2'}
  cs = crystalSymmetry(pg{1});
  right = SO3FunBingham([20 10 5 0],orientation(q,cs,c1));
  left = SO3FunBingham([20 10 5 0],orientation(q,c1,cs));
  assertEqual(right.eval(r),SO3FunBingham([20 10 5 0],orientation(q,cs.properGroup,c1)).eval(r), ...
    1e-10,['SO3FunBingham, crystal symmetry ' pg{1}])
  assertEqual(left.eval(r),SO3FunBingham([20 10 5 0],orientation(q,c1,cs.properGroup)).eval(r), ...
    1e-10,['SO3FunBingham, specimen symmetry ' pg{1}])
end

end

% =========================================================================
function checkComponents
% several h and r, also of different multiplicity, and one h or r for all of them

r = rotation.rand(100);
ss = specimenSymmetry('222');
v = vector3d.rand(2);
w = [.3;.7];

for cs = {crystalSymmetry('432'),crystalSymmetry('m-3m')}
  h = Miller({1,2,3},{0,0,1},cs{1});
  for id = {[1 2;1 2],[1 1;1 2],[1 2;1 1]}
    ih = id{1}(1,:); ir = id{1}(2,:);
    F = SO3FunCBF(h(unique(ih)),v(unique(ir)),w,ss,'halfwidth',30*degree);
    ref = 0;
    for k = 1:2
      ref = ref + eval(SO3FunCBF(h(ih(k)),v(ir(k)),w(k),ss,'halfwidth',30*degree),r);
    end
    name = sprintf('SO3FunCBF, %d h and %d r, %s',numel(unique(ih)),numel(unique(ir)),cs{1}.pointGroup);
    assertEqual(F.eval(r),ref,1e-10,name)
    assertEqual(eval(SO3FunHarmonic(F.calcFourier('bandwidth',32),cs{1},ss),r),ref,1e-3,[name ', calcFourier'])
    assert(numel(discreteSample(F,50)) == 50,'check_SO3FunEval: %s, discreteSample',name)
  end
end

end

% =========================================================================
function assertEqual(a,b,tol,name)

err = max(abs(a(:) - b(:))) / max(abs(b(:)));
assert(err < tol,'check_SO3FunEval: %s is off by %.2g',name,err)

end
