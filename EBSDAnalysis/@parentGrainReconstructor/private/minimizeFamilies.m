function [z,Q,props] = minimizeFamilies(model,k,z,props,progress)
% minimiser of E1 by proposing, expanding and refitting hosts (PEARL)
%
% A greedy cover of the child grains by area proposes the hosts: a child not yet explained
% proposes the best of its exact hosts on itself and its neighbours, refitted on the
% children it explains. Every proposal is expanded by a minimal cut over its flood, the children
% reached through children within the cap of the host and the ring around them. Then, until E1
% stops falling, neighbouring regions with hosts within the free zone are joined, the hosts are
% proposed again, regions split from their worst child and every host and its twins expanded. Expansions whose floods neither overlap nor touch share
% one cut.
%
% Input
%  model - energyModel
%  k     - scale of the misfit
%  z     - start labels, the host of a region is an exact host of its first child
%  props - seeds, their proposals and the hosts of the proposals, when given the cover is not computed
%  progress - called with the share of the work done, from 0 to 1
%
% Output
%  z     - region of every child
%  Q     - host @orientation of every region
%  props - seeds, their proposals and the hosts of the proposals of the cover
%
% References
%
% * H. Isack, Y. Boykov, Energy-based geometric multi-model fitting, International Journal of
% Computer Vision 97 (2012), 123-147.
%

n = numel(model.a); a = model.a; P = model.pairs; w = model.lambda * model.len;
cap = model.cap * k; free = model.freeZone * k; f = @(d,i) model.f(d,k,i);
nm = numel(model.members); nc = size(model.cand,2); nx = nm * nc;
K = @(Q) model.copies(Q,cap);

% neighbours and the pairs to them as compressed rows
nbr = [P(:,2);P(:,1)]; [nI,ord] = sort([P(:,1);P(:,2)]); nbr = nbr(ord);
eid = [1:size(P,1), 1:size(P,1)].'; eid = eid(ord); ptr = [0; cumsum(accumarray(nI,1,[n 1]))];

[~,first,z] = unique(z); Q = model.cand(first,1);
seenHosts = {}; splitKey = {}; splitHost = Q([]);
u = a .* f(bestFit((1:n).',z,K(Q)),1:n);

% progress: the cover by its position in the area order, most of the work when it is computed, then the rounds
if nargin < 5, progress = @(x) []; end
share = 0.8 * (nargin < 4 || isempty(props));
if share > 0, props = struct; [props.seed,props.sp,props.host] = proposals; end
expandFrom(props.seed,props.sp,props.host); hosts(0,0);

% rounds of re-proposal, splits and expansions, a move that raises E1 undone
for it = 1:8
  E0 = energy;
  phase(@merges); phase(@() hosts(2,2)); phase(@splits); phase(@expansions); phase(@() hosts(0,0));
  progress(share + (1 - share) * it/(it+1));
  if E0 - energy <= 1e-5 * abs(E0), break; end
end

% the helpers below share only the names of the workspace above, and assign only z, Q and u

  function [seed,sp,Hp] = proposals
    % a greedy cover of the children by area; the hosts of the next 64 children are proposed at
    % once and flooded one after another, a child only when no flood before has reached it within
    % the cap; a child reached within the cap but not within the free zone proposes its host
    % without a flood when the host lies more than twice the cap from the one that reached it, so
    % that a region is flooded once and a child of another parent still proposes; a host within
    % the free zone of an earlier one is another seed of that proposal, flooded only to the
    % neighbours of its seed
    [~,order] = sort(a,'descend'); done = false(n,1); by = zeros(n,1); seed = zeros(0,1); sp = seed; Hp = Q([]);
    while ~all(done)
      rest = find(~done(order)); b = order(rest(1:min(64,end))); nb = numel(b);
      s = [b; nbr(ranges(b))]; g = [(1:nb).'; repelem((1:nb).',ptr(b+1) - ptr(b),1)];
      cq = exact(b); h = refit(s,g,cq(bestHosts(s,g,repelem((1:nb).',nx,1),cq)));
      same = angle_outer(h,[Hp; h]) < free; nw = ~any(same(:,1:numel(Hp)),2);
      for t = 1:nb
        if done(b(t)) || by(b(t)) && angle(h(t),Hp(by(b(t)))) < 2*cap, done(b(t)) = true; continue; end
        if nw(t) && ~by(b(t))
          [S,~,dS] = flood(b(t),1,h(t)); x = dS < cap;
          if nnz(x) > 1, h(t) = refit(S(x),ones(nnz(x),1),h(t)); end
          [S,~,dS] = flood(b(t),1,h(t));
        else
          S = s(g == t); dS = bestFit(S,ones(numel(S),1),K(h(t)));
        end
        j = find(angle_outer(h(t),Hp) < free,1);
        if isempty(j), Hp = [Hp; h(t)]; j = numel(Hp); end %#ok<AGROW>
        r = S(dS < cap); by(r(~by(r))) = j; done(S(dS <= free)) = true; done(b(t)) = true;
        seed(end+1,1) = b(t); sp(end+1,1) = j; %#ok<AGROW>
      end
      progress(share * rest(nb)/n);
    end
  end

  function expandFrom(seeds,sp,Hp)
    % the proposals Hp flooded from the seeds of the proposals sp and expanded
    [S,p,dS] = flood(seeds,sp,Hp); expand(Hp,S,p,dS); compact;
  end

  function e = ranges(v)
    % positions in nbr of the neighbours of the children v
    len = ptr(v+1) - ptr(v);
    e = (1:sum(len)).' + repelem(ptr(v) - cumsum([0; len(1:end-1)]),len,1);
  end

  function X = exact(i)
    % the hosts under which the children i fit exactly, nx per child
    X = permute(model.cand(i,:) .* reshape(inv(model.members),1,1,[]),[2 3 1]); X = X(:);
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

  function D = bestFit(i,g,Kq)
    % smallest misfit of each child to a member of its host
    D = model.fit(i,Kq,g,true);
  end

  function best = bestHosts(i,g,cg,cq)
    % screen each group's candidate hosts on its two and ten largest children
    G = max([g; cg; 0]); best = zeros(G,1); if isempty(i) || isempty(cg), return; end
    Kq = K(cq); rk = rankIn(g,-a(i));
    [partial,~,bound] = screen(rk <= 2,true(size(cg)));
    in1 = rk <= 10;
    [F1,j,Fb] = screen(in1,partial <= bound(cg) + 1e-9*(bound(cg)+1));
    best(cg(j)) = j;
    keep = F1 < Fb(cg); keep(j) = false;

    % candidates whose fidelity on the next largest children already exceeds the bound dropped
    Fp = F1; lim = Fb(cg) + 1e-9*(Fb(cg) + 1);
    for lo = 10 * 2.^(0:nextpow2(max(rk)/10) - 2)
      Fp = Fp + fidPairs(rk > lo & rk <= 2*lo,keep); keep = keep & Fp <= lim;
    end
    F3 = F1 + fidPairs(~in1,keep); keep = find(keep & F3 < Fb(cg));
    [~,o] = sortrows([cg(keep) F3(keep)]); o = keep(o); o = o(diff([0; cg(o)]) ~= 0);
    best(cg(o)) = o;

    function [F,j,bound] = screen(rows,candidates)
      % score the largest children and take the full cost of their best candidate as an upper bound
      F = fidPairs(rows,candidates); F(~candidates) = inf;
      [~,o] = sortrows([cg F]); j = o(diff([0; cg(o)]) ~= 0);
      fullCost = F + fidPairs(~rows,ismember((1:numel(cg)).',j));
      bound = zeros(G,1); bound(cg(j)) = fullCost(j);
    end

    function F = fidPairs(rm,cm)
      % fidelity of the candidates cm on the children rm of their group
      if ~any(rm) || ~any(cm), F = zeros(numel(cg),1); return; end
      ri = find(rm); ci = find(cm);
      [x,y] = find(sparse(g(ri),1:numel(ri),1,G,numel(ri)).' * sparse(cg(ci),1:numel(ci),1,G,numel(ci)));
      x = ri(x(:)); y = ci(y(:));
      F = accumarray(y,a(i(x)) .* f(bestFit(i(x),y,Kq),i(x)),[numel(cg) 1]);
    end
  end

  function rk = rankIn(g,key)
    % rank of every element within its group g by ascending key
    [~,o] = sortrows([g key]); gs = g(o); fst = find([true; diff(gs) ~= 0]);
    rk = zeros(size(g)); rk(o) = (1:numel(g)).' - repelem(fst,diff([fst; numel(g)+1]),1) + 1;
  end

  function [Q,F] = refit(i,g,Q)
    [Q,F] = model.refit(i,g,Q,k);
  end

  function [S,p,dS] = flood(seeds,sp,Hp)
    % children reached from the seeds of the proposals sp through children within the cap of their
    % host, and the ring around them; the proposals in chunks of at most 5e7 marks
    m = max(1,floor(5e7/n));
    if numel(Hp) > m
      in = sp > m; [S,p,dS] = flood(seeds(~in),sp(~in),Hp(1:m));
      [S2,p2,d2] = flood(seeds(in),sp(in) - m,Hp(m+1:end)); S = [S; S2]; p = [p; p2 + m]; dS = [dS; d2];
      return
    end
    key = unique(seeds(:) + n*(sp(:)-1)); seen = false(n*numel(Hp),1); seen(key) = true;
    Kp = K(Hp); S = mod(key-1,n) + 1; p = (key - S)/n + 1; dS = bestFit(S,p,Kp);
    Ss = {S}; ps = {p}; ds = {dS};
    % the children of the last ring within the cap spread to their neighbours not yet seen
    while any(dS < cap)
      on = dS < cap; new = nbr(ranges(S(on))) + n*(repelem(p(on),ptr(S(on)+1) - ptr(S(on)),1) - 1);
      new = unique(new(~seen(new))); seen(new) = true;
      S = mod(new-1,n) + 1; p = (new - S)/n + 1; dS = bestFit(S,p,Kp);
      Ss{end+1} = S; ps{end+1} = p; ds{end+1} = dS; %#ok<AGROW>
    end
    S = vertcat(Ss{:}); p = vertcat(ps{:}); dS = vertcat(ds{:});
  end

  function expand(Hp,S,p,dS)
    % every proposal takes the children of its flood on the sink side of a minimal cut, kept
    % where E1 falls; floods that neither overlap nor touch share one cut

    % greedy colouring of the floods, the largest first
    np = numel(Hp); [p,o] = sort(p); S = S(o); dS = dS(o);
    bnd = [0; cumsum(accumarray(p,1,[np 1]))]; [~,big] = sort(diff(bnd),'descend');
    col = zeros(np,1); claim = false(n,1); nc = 0;
    for q = big.'
      Sq = S(bnd(q)+1:bnd(q+1));
      c = find(~any(claim(Sq,1:nc),1),1);
      if isempty(c), nc = nc + 1; c = nc; end
      if c > size(claim,2), claim(:,2*c) = false; end
      col(q) = c; claim([Sq; nbr(ranges(Sq))],c) = true;
    end

    % the floods of one colour after another, pl their proposals numbered within the colour
    R = numel(Q); Q = [Q; Hp];
    [cp,o] = sort(col(p)); S = S(o); p = p(o); dS = dS(o);
    cb = [0; cumsum(accumarray(cp,1,[max(col) 1]))]; loc = zeros(n,1);
    for c = 1:max(col)
      in = cb(c)+1:cb(c+1); Sc = S(in); pc = p(in); m = numel(Sc); sw0 = a(Sc) .* f(dS(in),Sc);
      [~,~,pl] = unique(pc); npc = max([pl; 0]);
      E = unique(eid(ranges(Sc))); Pe = P(E,:); we = w(E);
      loc(Sc) = 1:m; li = loc(Pe(:,1)); lj = loc(Pe(:,2)); loc(Sc) = 0;
      A = we .* (z(Pe(:,1)) ~= z(Pe(:,2)));
      oi = li & ~lj; oj = lj & ~li; bo = li & lj;
      acc = @(l,v,n) accumarray(l(:),v(:),[n 1]);
      delta = sw0 - u(Sc) + acc(li(oi),we(oi)-A(oi),m) + acc(lj(oj),we(oj)-A(oj),m);

      % the most a proposal can save is its unary gain and the old cuts within its flood
      gain = acc(pl,max(-delta,0),npc) + acc(pl(li(bo)),A(bo),npc);
      if ~any(gain > 1e-6), continue; end
      q = delta + acc(li(bo),we(bo)-A(bo),m) - acc(lj(bo),we(bo),m);
      T = expansionCut(q,li(bo),lj(bo),2*we(bo)-A(bo));

      % an interior edge is cut when exactly one end moves
      iMoves = T(li(bo)); jMoves = T(lj(bo));
      change = we(bo) .* xor(iMoves,jMoves) - A(bo) .* (iMoves | jMoves);
      dE = acc(pl(T),delta(T),npc) + acc(pl(li(bo)),change,npc);
      ok = T & dE(pl) < -1e-6;
      z(Sc(ok)) = R + pc(ok); u(Sc(ok)) = sw0(ok);
    end
  end

  function hosts(nTop,nWorst)
    % every host against the exact hosts of the nTop largest and nWorst worst children of its
    % region, the best refitted; single children take an exact host; a region whose members and
    % host gave no better host before is skipped
    R = numel(Q); cnt = accumarray(z,1,[R 1]); F = accumarray(z,u,[R 1]);
    one = find(cnt(z) == 1 & u > 0); Q(z(one)) = model.cand(one,1); u(one) = 0;

    r0 = find(cnt > 1 & F > 1e-9); key = regionKeys(r0,[nTop nWorst]); new = ~ismember(key,seenHosts);
    if ~any(new), return; end
    act = false(R,1); act(r0(new)) = true;
    i = find(act(z)); g = z(i); Qb = Q;
    if nTop || nWorst
      pay = i(u(i) > 0);
      pick = [top(i,-a(i),nTop); top(pay,-u(pay),nWorst)];
      reg = unique(g); cq = [Q(reg); exact(pick)]; cg = [reg; repelem(z(pick),nx,1)];
      best = bestHosts(i,g,cg,cq); Qb(reg) = cq(best(reg));
    end
    [Qb,Fb] = refit(i,g,Qb);
    better = Fb < F - 1e-9 & act; Q(better) = Qb(better);
    r = find(better(z));
    if ~isempty(r), u(r) = a(r) .* f(bestFit(r,z(r),K(Q)),r); end
    seenHosts = [seenHosts; key(new & ~better(r0))];
  end

  function key = regionKeys(r,tag)
    % the members and the host of every region r, and tag, as one char key each
    mem = accumarray(z,(1:n).',[numel(Q) 1],@(x) {sort(x).'}); q = [Q.a Q.b Q.c Q.d];
    key = arrayfun(@(j) char([typecast([tag q(j,:)],'uint16') typecast(uint32(mem{j}),'uint16')]),...
      r(:),'UniformOutput',false);
  end

  function s = top(i,key,num)
    % the num children of every region with the smallest key
    s = i(rankIn(z(i),key) <= num);
  end

  function merges
    % neighbouring regions whose hosts lie within the free zone, host to host or to a twin, joined
    % under the better of the two hosts or a refit on the union where E1 falls, closest pairs first
    e = z(P(:,1)) ~= z(P(:,2)); [pr,~,ic] = unique(sort([z(P(e,1)) z(P(e,2))],2),'rows');
    d = inf(size(pr,1),1);
    for m = 1:nm, d = min(d,angle(Q(pr(:,1)) .* model.members(m),Q(pr(:,2)))); end
    c = find(d < free); [~,o] = sort(d(c)); c = c(o); if isempty(c), return; end

    % the union under the better host or a refit from the host of the larger region
    [Fu,Hu] = model.join(z,Q,pr(c,:),k,false);
    Fz = accumarray(z,u,[numel(Q) 1]); L = accumarray(ic,w(e)); dE = Fu - Fz(pr(c,1)) - Fz(pr(c,2)) - L(c);

    % the pairs in order, each region once
    used = false(numel(Q),1);
    for q = find(dE < -1e-9).'
      A = pr(c(q),1); B = pr(c(q),2); if used(A) || used(B), continue; end
      used([A B]) = true; z(z == B) = A; Q(A) = Hu(q);
    end
    r = find(used(z)); u(r) = a(r) .* f(bestFit(r,z(r),K(Q)),r); compact;
  end

  function splits
    % from the worst child of every region a host fitted to the children that pay, remembered by
    % the members and the host of the region
    cnt = accumarray(z,1,[numel(Q) 1]); pay = find(u > 0 & cnt(z) > 1);
    if isempty(pay), return; end
    wst = top(pay,-u(pay),1); key = regionKeys(z(wst),[]); new = ~ismember(key,splitKey);
    if any(new)
      wn = wst(new); pay = pay(ismember(z(pay),z(wn))); cq = exact(wn); cg = repelem(z(wn),nx,1);
      hs = Q; best = bestHosts(pay,z(pay),cg,cq); hs(z(wn)) = cq(best(z(wn)));
      ex = pay(bestFit(pay,z(pay),K(hs)) < cap); hs = refit(ex,z(ex),hs);
      splitKey = [splitKey; key(new)]; splitHost = [splitHost; hs(z(wn))];
    end
    [~,at] = ismember(key,splitKey); expandFrom(wst,(1:numel(wst)).',splitHost(at));
  end

  function expansions
    % every host and the twins of the hosts of regions of two children or more
    R = numel(Q); cnt = accumarray(z,1,[R 1]); multi = find(cnt > 1); nt = nm - 1;
    tw = (Q(multi) .* model.members(2:end)).'; tw = tw(:);
    [mi,mloc] = ismember(z,multi); ci = find(mi);
    seeds = [(1:n).'; repmat(ci,nt,1)];
    sp = [z; R + nt*(repmat(mloc(ci),nt,1)-1) + repelem((1:nt).',numel(ci),1)];
    expandFrom(seeds,sp,[Q; tw]); hosts(0,0);
  end

end
