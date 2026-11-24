function [z,Q] = minimizeFamilies(model,k,z)
% minimiser of E1 by proposing, expanding and refitting hosts (PEARL)
%
% A greedy cover of the child grains by area proposes the hosts: a child not yet explained
% proposes the best of its 120 exact hosts on itself and its neighbours, refitted on the
% children it explains. Every proposal is expanded by a minimal cut over its flood, the children
% reached through children within the cap of the host and the ring around them. Then, until E1
% stops falling, the hosts are proposed again, regions split from their worst child and every
% host and its four twins expanded. Expansions whose floods neither overlap nor touch share
% one cut.
%
% Input
%  model - energyModel
%  k     - scale of the misfit
%  z     - start labels, the host of a region is an exact host of its first child
%
% Output
%  z - region of every child
%  Q - host @orientation of every region
%
% References
%
% * H. Isack, Y. Boykov, Energy-based geometric multi-model fitting, International Journal of
% Computer Vision 97 (2012), 123-147.
%

n = numel(model.a); a = model.a; P = model.pairs; w = model.lambda * model.len;
cap = model.cap * k; f = @(d) model.f(d,k);
d1 = @(i,Q) min(model.misfit(i,Q),[],2);

% neighbours as compressed rows
[I,o] = sort([P(:,1);P(:,2)]); nbr = [P(:,2);P(:,1)]; nbr = nbr(o);
ptr = [0; cumsum(accumarray(I,1,[n 1]))];

[~,first,z] = unique(z); Q = exact(first); Q = Q(1:120:end);
u = a .* f(d1(1:n,Q(z)));

% proposals by a greedy cover of the children by area; a proposal does not depend on the state,
% so they are computed for the next 64 children at once and kept in the order of the cover
[~,order] = sort(a,'descend'); done = false(n,1); seed = zeros(0,1); Hp = Q([]);
while ~all(done)
  b = order(~done(order)); b = b(1:min(64,end)); nb = numel(b);
  s = [b; nbr(ranges(b))]; g = [(1:nb).'; repelem((1:nb).',ptr(b+1) - ptr(b),1)];
  cq = exact(b); h = refit(s,g,cq(bestHosts(s,g,repelem((1:nb).',120,1),cq)));
  [S,p,dS] = flood(b,(1:nb).',h); x = dS < cap; cnt = accumarray(p(x),1,[nb 1]); x = x & cnt(p) > 1;
  h = refit(S(x),p(x),h); [S,p,dS] = flood(b,(1:nb).',h);
  ex = accumarray(p,(1:numel(p)).',[nb 1],@(r) {S(r(dS(r) <= model.freeZone * k))});
  for t = 1:nb
    if done(b(t)), continue; end
    done(ex{t}) = true; done(b(t)) = true; seed(end+1,1) = b(t); Hp = [Hp; h(t)]; %#ok<AGROW>
  end
end
[S,p,dS] = flood(seed,(1:numel(seed)).',Hp);
expand(Hp,S,p,dS); compact; hosts(0,0);

% rounds of re-proposal, splits and expansions, a move that raises E1 undone
for it = 1:8
  E0 = energy;
  phase(@() hosts(2,2)); phase(@splits); phase(@expansions); phase(@() hosts(0,0));
  if E0 - energy < 1e-5 * abs(E0), break; end
end

  function e = ranges(v)
    % positions in nbr of the neighbours of the children v
    len = ptr(v+1) - ptr(v);
    e = (1:sum(len)).' + repelem(ptr(v) - cumsum([0; len(1:end-1)]),len,1);
  end

  function X = exact(i)
    % the 120 hosts under which the children i fit exactly, 120 per child
    X = permute(model.cand(i,:) .* reshape(inv(model.members),1,1,5),[2 3 1]); X = X(:);
  end

  function e = energy
    e = sum(u) + sum(w(z(P(:,1)) ~= z(P(:,2))));
  end

  function phase(move)
    z0 = z; Q0 = Q; u0 = u; Ep = energy;
    move();
    if energy > Ep + 1e-6, z = z0; Q = Q0; u = u0; end
  end

  function compact
    % regions as connected components, every host kept
    e = z(P(:,1)) == z(P(:,2));
    c = conncomp(graph(P(e,1),P(e,2),[],n)).';
    [~,fst] = unique(c); Q = Q(z(fst)); z = c;
  end

  function best = bestHosts(i,g,cg,cq,num)
    % for every group g of the children i the num candidate hosts cq of the group cg of lowest
    % fidelity, best first
    if nargin < 5, num = 1; end
    G = max([g; cg]);
    [r,c] = find(sparse(g,1:numel(g),1,G,numel(g)).' * sparse(cg,1:numel(cg),1,G,numel(cg)));
    F = accumarray(c,a(i(r)) .* f(d1(i(r),cq(c))),[numel(cg) 1]);
    [~,o] = sortrows([cg F]); fst = find([true; diff(cg(o)) ~= 0]);
    rank = (1:numel(o)).' - repelem(fst,diff([fst; numel(o)+1]),1) + 1; s = rank <= num;
    best = zeros(G,num); best(sub2ind([G num],cg(o(s)),rank(s))) = o(s);
  end

  function [Q,F] = refit(i,g,Q)
    % hosts Q of the groups g as the area weighted mean of the votes of their children, kept while
    % the fidelity falls; a child votes for the host that puts a member onto its nearest candidate
    D = model.misfit(i,Q(g)); F = accumarray(g,a(i) .* f(min(D,[],2)),[numel(Q) 1]);
    on = true(size(F)) & ~isempty(i);
    for iter = 1:5
      r = find(on(g)); ir = i(r); gr = g(r);
      [d,m] = min(D(r,:),[],2); hM = Q(gr) .* model.members(m).';
      [~,v] = min(angle(model.cand(ir,:),hM),[],2);
      vote = project2FundamentalRegion(model.cand(sub2ind(size(model.cand),ir,v)),hM) .* ...
        inv(model.members(m).');
      Qg = Q(gr); wv = a(ir) .* (d < cap) .* sign(vote.a.*Qg.a + vote.b.*Qg.b + vote.c.*Qg.c + vote.d.*Qg.d);
      S = @(x) accumarray(gr,wv .* x,[numel(Q) 1]);
      Q2 = orientation(normalize(quaternion(S(vote.a),S(vote.b),S(vote.c),S(vote.d))),Q.CS);
      D2 = model.misfit(ir,Q2(gr)); F2 = accumarray(gr,a(ir) .* f(min(D2,[],2)),[numel(Q) 1]);
      on = on & accumarray(gr,wv ~= 0,[numel(Q) 1]) > 0 & F2 < F - 1e-9;
      Q(on) = Q2(on); F(on) = F2(on); D(r(on(gr)),:) = D2(on(gr),:);
      if ~any(on), break; end
    end
  end

  function [S,p,dS] = flood(seeds,sp,Hp)
    % children reached from the seeds of the proposals sp through children within the cap of their
    % host, and the ring around them
    key = unique(seeds(:) + n*(sp(:)-1));
    S = mod(key-1,n) + 1; p = (key - S)/n + 1; dS = d1(S,Hp(p)); front = find(dS < cap);
    while ~isempty(front)
      new = unique(nbr(ranges(S(front))) + n*(repelem(p(front),ptr(S(front)+1) - ptr(S(front)),1) - 1));
      new = new(~ismember(new,key)); key = [key; new]; %#ok<AGROW>
      Sn = mod(new-1,n) + 1; pn = (new - Sn)/n + 1; dn = d1(Sn,Hp(pn));
      front = numel(S) + find(dn < cap); S = [S; Sn]; p = [p; pn]; dS = [dS; dn]; %#ok<AGROW>
    end
  end

  function expand(Hp,S,p,dS)
    % every proposal takes the children of its flood on the sink side of a minimal cut, kept
    % where E1 falls; floods that neither overlap nor touch share one cut

    % greedy colouring of the floods, the largest first
    np = numel(Hp); [p,o] = sort(p); S = S(o); dS = dS(o);
    bnd = [0; cumsum(accumarray(p,1,[np 1]))]; [~,big] = sort(diff(bnd),'descend');
    col = zeros(np,1); claim = false(n,0);
    for q = big.'
      Sq = S(bnd(q)+1:bnd(q+1));
      c = find(~any(claim(Sq,:),1),1);
      if isempty(c), c = size(claim,2) + 1; claim(:,c) = false; end
      col(q) = c; claim([Sq; nbr(ranges(Sq))],c) = true;
    end

    R = numel(Q); Q = [Q; Hp];
    for c = 1:max(col)
      in = col(p) == c; Sc = S(in); pc = p(in); m = numel(Sc); sw0 = a(Sc) .* f(dS(in));
      loc = zeros(n,1); loc(Sc) = 1:m; li = loc(P(:,1)); lj = loc(P(:,2));
      A = w .* (z(P(:,1)) ~= z(P(:,2)));
      oi = li & ~lj; oj = lj & ~li; bo = li & lj;
      acc = @(l,s,v) accumarray(l(s),v(s),[m 1]);
      keep = u(Sc) + acc(li,oi,A) + acc(lj,oj,A);
      sw = sw0 + acc(li,oi,w) + acc(lj,oj,w) + acc(li,bo,w-A) - acc(lj,bo,w);
      lo = min(keep,sw);
      G = digraph([repmat(m+1,m,1); (1:m).'; li(bo)],[(1:m).'; repmat(m+2,m,1); lj(bo)],...
        [sw-lo; keep-lo; 2*w(bo)-A(bo)],m+2);
      [~,~,cs] = maxflow(G,m+1,m+2);
      T = true(m,1); T(cs(cs <= m)) = false;

      % change of E1 per proposal
      zn = z; zn(Sc(T)) = R + pc(T); pOf = zeros(n,1); pOf(Sc(T)) = pc(T);
      e = pOf(P(:,1)) | pOf(P(:,2));
      dE = accumarray(pc(T),sw0(T) - u(Sc(T)),[np 1]) + ...
        accumarray(max(pOf(P(e,1)),pOf(P(e,2))),w(e) .* ...
        ((zn(P(e,1)) ~= zn(P(e,2))) - (z(P(e,1)) ~= z(P(e,2)))),[np 1]);
      ok = T & dE(pc) < -1e-6;
      z(Sc(ok)) = R + pc(ok); u(Sc(ok)) = sw0(ok);
    end
  end

  function hosts(nTop,nWorst)
    % every host against the exact hosts of the nTop largest and nWorst worst children of its
    % region: the three best on its five largest children and the host itself compared on all
    % children, the best refitted; single children take an exact host
    R = numel(Q); cnt = accumarray(z,1,[R 1]); F = accumarray(z,u,[R 1]);
    one = find(cnt(z) == 1 & u > 0); X = exact(one); Q(z(one)) = X(1:120:end); u(one) = 0;

    i = find(cnt(z) > 1); g = z(i); pay = i(u(i) > 0);
    pick = [top(i,-a(i),nTop); top(pay,-u(pay),nWorst)];
    reg = unique(g); cq = [Q(reg); exact(pick)]; cg = [reg; repelem(z(pick),120,1)];
    smp = top(i,-a(i),5); best = bestHosts(smp,z(smp),cg,cq,3); best = best(reg,:);
    c = [(1:numel(reg)).'; best(best > 0)]; best = bestHosts(i,g,cg(c),cq(c));
    Qb = Q; Qb(reg) = cq(c(best(reg)));
    [Qb,Fb] = refit(i,g,Qb);
    better = Fb < F - 1e-9 & cnt > 1; Q(better) = Qb(better);
    r = find(better(z)); u(r) = a(r) .* f(d1(r,Q(z(r))));
  end

  function s = top(i,key,num)
    % the num children of every region with the smallest key
    [~,o] = sortrows([z(i) key]); g = z(i(o));
    fst = find([true; diff(g) ~= 0]); rank = (1:numel(g)).' - repelem(fst,diff([fst; numel(g)+1]),1) + 1;
    s = i(o(rank <= num));
  end

  function splits
    % from the worst child of every region a host fitted to the children that pay
    cnt = accumarray(z,1,[numel(Q) 1]); pay = find(u > 0 & cnt(z) > 1);
    if isempty(pay), return; end
    wst = top(pay,-u(pay),1); cq = exact(wst); cg = repelem(z(wst),120,1);
    hs = Q; best = bestHosts(pay,z(pay),cg,cq); hs(z(wst)) = cq(best(z(wst)));
    ex = pay(d1(pay,hs(z(pay))) < cap); hs = refit(ex,z(ex),hs);
    [S,p,dS] = flood(wst,(1:numel(wst)).',hs(z(wst)));
    expand(hs(z(wst)),S,p,dS); compact;
  end

  function expansions
    % every host and the four twins of the hosts of regions of two children or more
    R = numel(Q); cnt = accumarray(z,1,[R 1]); multi = find(cnt > 1);
    tw = (Q(multi) .* model.members(2:5)).'; tw = tw(:);
    [mi,mloc] = ismember(z,multi); ci = find(mi);
    seeds = [(1:n).'; repmat(ci,4,1)];
    sp = [z; R + 4*(repmat(mloc(ci),4,1)-1) + repelem((1:4).',numel(ci),1)];
    [S,p,dS] = flood(seeds,sp,[Q; tw]);
    expand([Q; tw],S,p,dS); compact; hosts(0,0);
  end

end
