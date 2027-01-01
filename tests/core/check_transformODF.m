function check_transformODF
% the child ODF with a variant selection is the texture of drawn variants

rng(0);
csP = crystalSymmetry('432','mineral','fcc');
csC = crystalSymmetry('432','mineral','bcc');
p2c = orientation.NishiyamaWassermann(csP,csC);

checkSelectionFunction(p2c);
checkVariantNumber(p2c);

end

% ---------------------------------------------------------------------------------

function checkSelectionFunction(p2c)
% random parents, one child of each

m = normalize(vector3d(1,1,1)); b = normalize(vector3d(-1,0,1)); l = normalize(vector3d(1,2,4));
w = SO3FunHandle(@(ori) reshape(exp(6 * dot(rotation(ori)*m,l,'noSymmetry') .* ...
  dot(rotation(ori)*b,l,'noSymmetry')),size(ori)),stripSym(p2c.CS));

odfC = transformODF(uniformODF(p2c.CS),p2c,'variantSelection',w,'bandwidth',24);

% draw a variant with the chances w(g * inv(q)) / sum over q
n = 50000;
g = orientation(rotation.rand(n),p2c.CS) * inv(p2c.CS.properGroup.rot);
p = cumsum(w.eval(g),2);
v = 1 + sum(rand(n,1) .* p(:,end) > p,2);
oriC = subSet(g,sub2ind(size(g),(1:n).',v)) * inv(p2c); %#ok<MINV>

compare(odfC,oriC,'selection function');

end

% ---------------------------------------------------------------------------------

function checkVariantNumber(p2c)
% a variant number means the same as in orientation/variants

odfP = unimodalODF(orientation.byEuler(20*degree,30*degree,40*degree,p2c.CS),'halfwidth',25*degree);
odfC = transformODF(odfP,p2c,'variantSelection',3,'bandwidth',24);

compare(odfC,variants(p2c,odfP.discreteSample(50000),3*ones(50000,1)),'variant number');

end

% ---------------------------------------------------------------------------------

function compare(odfC,oriC,name)
% both densities smoothed with the same kernel, the tolerance about twice the scatter of 50000 children

psi = SO3DeLaValleePoussinKernel('halfwidth',15*degree);
ori = orientation.rand(1000,odfC.CS);
direct = eval(conv(odfC,psi),ori);
drawn = eval(calcDensity(oriC,'kernel',psi),ori);

assert(abs(mean(odfC) - 1) < 0.02,'%s: the child ODF has mean %.3f',name,mean(odfC));
assert(std(direct) > 0.05,'%s: the child ODF is uniform',name);
assert(sqrt(mean((direct - drawn).^2)) < 0.02 * max(direct), ...
  '%s: the child ODF differs from the drawn variants',name);

end
