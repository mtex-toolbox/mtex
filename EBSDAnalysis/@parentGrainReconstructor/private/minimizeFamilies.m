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
cap = model.cap * k; free = model.freeZone * k; f = @(d) model.f(d,k);
nm = numel(model.members); nc = size(model.cand,2); nx = nm * nc;
K = @(Q) model.copies(Q,cap);

% neighbours and the pairs to them as compressed rows
nbr = [P(:,2);P(:,1)]; [nI,ord] = sort([P(:,1);P(:,2)]); nbr = nbr(ord);
eid = [1:size(P,1), 1:size(P,1)].'; eid = eid(ord); ptr = [0; cumsum(accumarray(nI,1,[n 1]))];

[~,first,z] = unique(z); Q = exact(first); Q = Q(1:nx:end);
seenHosts = {}; splitKey = {}; splitHost = Q([]);
u = a .* f(min(dg((1:n).',z,K(Q)),[],2));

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
  if E0 - energy < 1e-5 * abs(E0), break; end
end

% the helpers below share only the names of the workspace above, and assign only z, Q and u

  function [seed,sp,Hp] = proposals
    % a greedy cover of the children by area; a proposal does not depend on the state, so they
    % are computed for the next 64 children at once and kept in the order of the cover; a host
    % within the free zone of an earlier one is another seed of that proposal, flooded only to
    % the neighbours of its seed
    [~,order] = sort(a,'descend'); done = false(n,1); seed = zeros(0,1); sp = seed; Hp = Q([]);
    while ~all(done)
      rest = find(~done(order)); b = order(rest(1:min(64,end))); nb = numel(b);
      s = [b; nbr(ranges(b))]; g = [(1:nb).'; repelem((1:nb).',ptr(b+1) - ptr(b),1)];
      cq = exact(b); h = refit(s,g,cq(bestHosts(s,g,repelem((1:nb).',nx,1),cq)));
      nH = numel(Hp); same = angle_outer(h,[Hp; h]) < free; nw = find(~any(same(:,1:nH),2));
      [S,p,dS] = flood(b(nw),(1:numel(nw)).',h(nw)); x = dS < cap;
      cnt = accumarray(p(x),1,[numel(nw) 1]); x = x & cnt(p) > 1;
      h(nw) = refit(S(x),p(x),h(nw)); [S,p,dS] = flood(b(nw),(1:numel(nw)).',h(nw));
      in = ~ismember(g,nw); S = [S; s(in)]; p = [nw(p); g(in)]; dS = [dS; min(dg(s(in),g(in),K(h)),[],2)];
      ex = accumarray(p,(1:numel(p)).',[nb 1],@(r) {S(r(dS(r) <= free))});
      same = angle_outer(h,[Hp; h]) < free; id = [1:nH zeros(1,nb)];
      for t = 1:nb
        if done(b(t)), continue; end
        done(ex{t}) = true; done(b(t)) = true;
        j = id(find(same(t,:) & id > 0,1));
        if isempty(j), Hp = [Hp; h(t)]; j = numel(Hp); id(nH+t) = j; end %#ok<AGROW>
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

  function D = dg(i,g,Kq)
    % misfits of the children i to the members of the hosts of the copies Kq(:,:,:,g)
    D = model.fit(i,Kq,g);
  end

  function best = bestHosts(i,g,cg,cq)
    % for every group g of the children i the candidate host cq of the group cg of lowest fidelity;
    % ranked first on the ten largest children, then on all only the candidates whose fidelity on
    % these ten stays below the full fidelity of the best of them
    G = max([g; cg; 0]); best = zeros(G,1); if isempty(i) || isempty(cg), return; end
    Kq = K(cq); rk = rankIn(g,-a(i)); in1 = rk <= 10;
    F1 = fidPairs(in1,true(size(cg)));
    [~,o] = sortrows([cg F1]); j = o(diff([0; cg(o)]) ~= 0); best(cg(j)) = j;
    Fb = zeros(G,1); Fj = F1 + fidPairs(~in1,ismember((1:numel(cg)).',j)); Fb(cg(j)) = Fj(j);
    keep = F1 < Fb(cg); keep(j) = false;

    % candidates whose fidelity on the next largest children already exceeds the bound dropped
    Fp = F1; lim = Fb(cg) + 1e-9*(Fb(cg) + 1);
    for lo = 10 * 2.^(0:nextpow2(max(rk)/10) - 2)
      Fp = Fp + fidPairs(rk > lo & rk <= 2*lo,keep); keep = keep & Fp <= lim;
    end
    F3 = F1 + fidPairs(~in1,keep); keep = find(keep & F3 < Fb(cg));
    [~,o] = sortrows([cg(keep) F3(keep)]); o = keep(o); o = o(diff([0; cg(o)]) ~= 0);
    best(cg(o)) = o;

    function F = fidPairs(rm,cm)
      % fidelity of the candidates cm on the children rm of their group
      ri = find(rm); ci = find(cm);
      [x,y] = find(sparse(g(ri),1:numel(ri),1,G,numel(ri)).' * sparse(cg(ci),1:numel(ci),1,G,numel(ci)));
      x = ri(x(:)); y = ci(y(:));
      F = accumarray(y,a(i(x)) .* f(min(model.fit(i(x),Kq,y),[],2)),[numel(cg) 1]);
    end
  end

  function rk = rankIn(g,key)
    % rank of every element within its group g by ascending key
    [~,o] = sortrows([g key]); gs = g(o); fst = find([true; diff(gs) ~= 0]);
    rk = zeros(size(g)); rk(o) = (1:numel(g)).' - repelem(fst,diff([fst; numel(g)+1]),1) + 1;
  end

  function [Q,F] = refit(i,g,Q)
    % hosts Q of the groups g as the area weighted mean of the votes of their children, kept while
    % the fidelity falls; a child votes for the host that puts a member onto its nearest candidate
    D = dg(i,g,K(Q)); F = accumarray(g,a(i) .* f(min(D,[],2)),[numel(Q) 1]);
    act = unique(g); loc = zeros(numel(Q),1);
    for iter = 1:5
      if isempty(act), break; end
      loc(act) = 1:numel(act); r = find(loc(g)); ir = i(r); gr = loc(g(r)); Qa = Q(act);

      % the candidate nearest a copy x of a member votes for cand * inv(x) * host
      [d,m] = min(D(r,:),[],2); x = reshape(K(Qa),4,[],nm*numel(act));
      x = x(:,:,sub2ind([nm numel(act)],m,gr)); c = size(x,2);
      [~,j] = max(reshape(abs(pagemtimes(x,'transpose',model.candFR(:,:,ir),'none')),c*nc,[]),[],1);
      [jc,jv] = ind2sub([c nc],j(:));
      x = x(:,sub2ind([c numel(ir)],jc,(1:numel(ir)).')); y = model.candFR(:,sub2ind([nc n],jv,ir));
      q = @(x) quaternion(x(1,:).',x(2,:).',x(3,:).',x(4,:).');
      vote = q(y) .* inv(q(x)) .* quaternion(Qa(gr));
      Qg = Qa(gr); wv = a(ir) .* (d < cap) .* sign(vote.a.*Qg.a + vote.b.*Qg.b + vote.c.*Qg.c + vote.d.*Qg.d);
      S = @(x) accumarray(gr,wv .* x,[numel(act) 1]);
      Q2 = orientation(normalize(quaternion(S(vote.a),S(vote.b),S(vote.c),S(vote.d))),Q.CS);
      D2 = dg(ir,gr,K(Q2)); F2 = accumarray(gr,a(ir) .* f(min(D2,[],2)),[numel(act) 1]);

      on = accumarray(gr,wv ~= 0,[numel(act) 1]) > 0 & F2 < F(act) - 1e-9;
      Q(act(on)) = Q2(on); F(act(on)) = F2(on); D(r(on(gr)),:) = D2(on(gr),:);
      loc(act) = 0; act = act(on);
    end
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
    Kp = K(Hp); dS1 = @(S,p) min(dg(S,p,Kp),[],2);
    S = mod(key-1,n) + 1; p = (key - S)/n + 1; dS = dS1(S,p); front = find(dS < cap);
    while ~isempty(front)
      new = unique(nbr(ranges(S(front))) + n*(repelem(p(front),ptr(S(front)+1) - ptr(S(front)),1) - 1));
      new = new(~seen(new)); seen(new) = true;
      Sn = mod(new-1,n) + 1; pn = (new - Sn)/n + 1; dn = dS1(Sn,pn);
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
      E = unique(eid(ranges(Sc))); Pe = P(E,:); we = w(E);
      loc = zeros(n,1); loc(Sc) = 1:m; li = loc(Pe(:,1)); lj = loc(Pe(:,2));
      A = we .* (z(Pe(:,1)) ~= z(Pe(:,2)));
      oi = li & ~lj; oj = lj & ~li; bo = li & lj;
      acc = @(l,s,v) accumarray(l(s),v(s),[m 1]);
      keep = u(Sc) + acc(li,oi,A) + acc(lj,oj,A);
      sw = sw0 + acc(li,oi,we) + acc(lj,oj,we) + acc(li,bo,we-A) - acc(lj,bo,we);
      lo = min(keep,sw);
      G = digraph([repmat(m+1,m,1); (1:m).'; li(bo)],[(1:m).'; repmat(m+2,m,1); lj(bo)],...
        [sw-lo; keep-lo; 2*we(bo)-A(bo)],m+2);
      [~,~,cs] = maxflow(G,m+1,m+2);
      T = true(m,1); T(cs(cs <= m)) = false;

      % change of E1 per proposal
      zn = z; zn(Sc(T)) = R + pc(T); pOf = zeros(n,1); pOf(Sc(T)) = pc(T);
      e = pOf(Pe(:,1)) | pOf(Pe(:,2));
      dE = accumarray(pc(T),sw0(T) - u(Sc(T)),[np 1]) + ...
        accumarray(max(pOf(Pe(e,1)),pOf(Pe(e,2))),we(e) .* ...
        ((zn(Pe(e,1)) ~= zn(Pe(e,2))) - (z(Pe(e,1)) ~= z(Pe(e,2)))),[np 1]);
      ok = T & dE(pc) < -1e-6;
      z(Sc(ok)) = R + pc(ok); u(Sc(ok)) = sw0(ok);
    end
  end

  function hosts(nTop,nWorst)
    % every host against the exact hosts of the nTop largest and nWorst worst children of its
    % region, the best refitted; single children take an exact host; a region whose members and
    % host gave no better host before is skipped
    R = numel(Q); cnt = accumarray(z,1,[R 1]); F = accumarray(z,u,[R 1]);
    one = find(cnt(z) == 1 & u > 0); X = exact(one); Q(z(one)) = X(1:nx:end); u(one) = 0;

    r0 = find(cnt > 1); key = regionKeys(r0,[nTop nWorst]); new = ~ismember(key,seenHosts);
    act = false(R,1); act(r0(new)) = true;
    i = find(act(z)); g = z(i); pay = i(u(i) > 0);
    pick = [top(i,-a(i),nTop); top(pay,-u(pay),nWorst)];
    reg = unique(g); cq = [Q(reg); exact(pick)]; cg = [reg; repelem(z(pick),nx,1)];
    best = bestHosts(i,g,cg,cq); Qb = Q; Qb(reg) = cq(best(reg));
    [Qb,Fb] = refit(i,g,Qb);
    better = Fb < F - 1e-9 & act; Q(better) = Qb(better);
    r = find(better(z)); u(r) = a(r) .* f(min(dg(r,z(r),K(Q)),[],2));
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
    c = find(d < free); [~,o] = sort(d(c)); c = c(o); nq = numel(c); if nq == 0, return; end

    % the children of both regions of every candidate pair, grouped by the pair
    [~,zo] = sort(z); rp = [0; cumsum(accumarray(z,1,[numel(Q) 1]))]; rl = [pr(c,1); pr(c,2)];
    len = rp(rl+1) - rp(rl); i = zo((1:sum(len)).' + repelem(rp(rl) - cumsum([0; len(1:end-1)]),len,1));
    g = repelem([1:nq 1:nq].',len,1);

    % fidelity of the union under either host and under a refit from the host of the larger region
    qa = Q(pr(c,1)); qb = Q(pr(c,2)); ar = accumarray(z,a,[numel(Q) 1]); sw = ar(pr(c,2)) > ar(pr(c,1));
    q0 = qa; q0(sw) = qb(sw); [qr,Fr] = refit(i,g,q0);
    fid = @(q) accumarray(g,a(i) .* f(min(dg(i,g,K(q)),[],2)),[nq 1]);
    [Fu,b] = min([fid(qa) fid(qb) Fr],[],2); Hu = [qa qb qr]; Hu = Hu(sub2ind([nq 3],(1:nq).',b));
    Fz = accumarray(z,u,[numel(Q) 1]); L = accumarray(ic,w(e)); dE = Fu - Fz(pr(c,1)) - Fz(pr(c,2)) - L(c);

    % the pairs in order, each region once
    used = false(numel(Q),1);
    for q = find(dE < -1e-9).'
      A = pr(c(q),1); B = pr(c(q),2); if used(A) || used(B), continue; end
      used([A B]) = true; z(z == B) = A; Q(A) = Hu(q);
    end
    r = find(used(z)); u(r) = a(r) .* f(min(dg(r,z(r),K(Q)),[],2)); compact;
  end

  function splits
    % from the worst child of every region a host fitted to the children that pay, remembered by
    % the members and the host of the region
    cnt = accumarray(z,1,[numel(Q) 1]); pay = find(u > 0 & cnt(z) > 1);
    if isempty(pay), return; end
    wst = top(pay,-u(pay),1); key = regionKeys(z(wst),[]); new = ~ismember(key,splitKey);
    wn = wst(new); pay = pay(ismember(z(pay),z(wn))); cq = exact(wn); cg = repelem(z(wn),nx,1);
    hs = Q; best = bestHosts(pay,z(pay),cg,cq); hs(z(wn)) = cq(best(z(wn)));
    ex = pay(min(dg(pay,z(pay),K(hs)),[],2) < cap); hs = refit(ex,z(ex),hs);
    splitKey = [splitKey; key(new)]; splitHost = [splitHost; hs(z(wn))];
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
