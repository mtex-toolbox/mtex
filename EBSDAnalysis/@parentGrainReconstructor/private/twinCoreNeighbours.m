function ring = twinCoreNeighbours(lab,i,j,nm)
% the children in or next to a core, three children or more connected on one twin, by twin

n = numel(lab);
same = lab(i) == lab(j) & lab(i) > 1;
a = i(same); b = j(same);
degree = accumarray([a(:); b(:)],1,[n 1]);

% every twin in a core has two neighbours on the twin or touches one that does
core = degree >= 2;
edge = core(a) | core(b);
core([a(edge); b(edge)]) = true;
ring = false(n,nm-1);
ring(sub2ind(size(ring),find(core),lab(core)-1)) = true;
x = core(i); ring(sub2ind(size(ring),j(x),lab(i(x))-1)) = true;
x = core(j); ring(sub2ind(size(ring),i(x),lab(j(x))-1)) = true;

end
