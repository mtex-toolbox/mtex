function [mv,better,Enew] = expansionMove(al,fam,L,unary,u,rp,re,ei,ej,edgeType,W,code,Ecur)
% the expansion move to member al on the families fam: the pixels that take al, the families whose
% energy falls and the energy of every family after the move
%
% Input
%  L, unary - member of every pixel and its unary cost
%  u        - unary cost of every pixel and member
%  rp, re   - family of every pixel and of every edge, re nondecreasing
%  ei, ej   - pixels of the edges, edgeType their row of W
%  W, code  - price W(edgeType,code(li,lj)) of an edge between members li and lj
%  Ecur     - energy of every family
%
% expansionMoveC computes the same family by family where it is compiled, this code is its fallback

persistent hasMex
if isempty(hasMex), hasMex = exist('expansionMoveC','file') == 3; end
if hasMex
  [mv,better,Enew] = expansionMoveC(al,fam,L,unary,u,rp,re,ei,ej,edgeType,W,code,Ecur);
  return
end

[np,nm] = size(u); nR = numel(fam);
price = @(li,lj,t) W(t + size(W,1) * code(li + nm*(lj - 1)));
pp = find(fam(rp)); ee = find(fam(re));
m = numel(pp); map = zeros(np,1); map(pp) = 1:m; ii = map(ei(ee)); jj = map(ej(ee));
li = L(ei(ee)); lj = L(ej(ee)); t = edgeType(ee);
Aq = price(li,lj,t); B = price(li,al,t); C = price(al,lj,t);
q = u(pp,al) - unary(pp) + accumarray(ii,C - Aq,[m 1]) - accumarray(jj,C,[m 1]);
move = expansionCut(q,ii,jj,max(B + C - Aq,0));
new = L(pp); new(move) = al;
Enew = accumarray(rp(pp),u(sub2ind([np nm],pp,new)),[nR 1]) + ...
  accumarray(re(ee),price(new(ii),new(jj),t),[nR 1]);
better = fam & Enew < Ecur - 1e-9;
mv = pp(move & better(rp(pp)));

end
