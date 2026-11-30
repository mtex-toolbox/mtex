function move = expansionCut(q,i,j,w)
% sink side of the cut with unary switching costs q and directed edge capacities w

q = q(:); n = numel(q); source = n+1; sink = n+2;
pos = find(q > 0); neg = find(q < 0);
G = sparse([i(:); repmat(source,numel(pos),1); neg(:)],...
  [j(:); pos(:); repmat(sink,numel(neg),1)],[w(:); q(pos); -q(neg)],sink,sink);
[~,~,keep] = maxflow(digraph(G),source,sink,'searchtrees');
move = true(n,1);
move(keep(keep <= n)) = false;

end
