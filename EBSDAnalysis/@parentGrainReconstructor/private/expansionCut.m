function move = expansionCut(q,i,j,w)
% sink side of the cut with unary switching costs q and directed edge capacities w

q = q(:); n = numel(q); source = n+1; sink = n+2;
pos = find(q > 0); neg = find(q < 0); i = i(:); j = j(:); e = w(:) ~= 0;
G = sparse([i(e); repmat(source,numel(pos),1); neg(:)],...
  [j(e); pos(:); repmat(sink,numel(neg),1)],[w(e); q(pos); -q(neg)],sink,sink);
[~,~,keep] = maxflow(digraph(G),source,sink,'searchtrees');
move = true(n,1);
move(keep(keep <= n)) = false;

end
