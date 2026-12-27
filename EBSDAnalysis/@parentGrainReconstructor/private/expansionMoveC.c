/*
 * expansionMoveC - one expansion move of minimizePixels on every family it is asked for
 *
 *   [mv,better,Enew] = expansionMoveC(al,fam,L,unary,u,rp,re,ei,ej,edgeType,W,code,Ecur)
 *
 * Input
 *  al       - the member to expand
 *  fam      - nR x 1 logical, the families to try
 *  L        - np x 1, member of every pixel
 *  unary    - np x 1, its unary cost, u(p,L(p))
 *  u        - np x nm, unary cost of every member
 *  rp       - np x 1, family of every pixel
 *  re       - nE x 1, family of every edge, nondecreasing
 *  ei, ej   - nE x 1, pixels of the edges
 *  edgeType - nE x 1, row of W
 *  W        - price of an edge type (row) and a column code(li,lj)
 *  code     - nm x nm, column of W for a pair of members
 *  Ecur     - nR x 1, energy of every family
 *
 * Output
 *  mv    - pixels that take al, in the families whose energy falls
 *  better - nR x 1 logical, those families: fam and Enew < Ecur - 1e-9
 *  Enew  - nR x 1, energy of every family after the move, 0 outside fam
 *
 * Family by family the pixels that take al are the sink side of a minimum cut, the nodes not
 * reachable from the source in the residual graph of a maximum flow, by search trees with
 * timestamps and distances as in
 *
 *  Y. Boykov, V. Kolmogorov, An experimental comparison of min-cut/max-flow algorithms for energy
 *  minimization in vision, IEEE TPAMI 26 (2004), 1124-1137.
 *
 * The sums run in the order accumarray takes them, so that expansionMove computes the same numbers.
 */

#include "mex.h"
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#define TERMINAL (-1)
#define ORPHAN (-2)
#define FREE (-3)

typedef int32_t idx;

/* the graph of one family, its nodes 0..n-1; the families run in parallel, one graph per thread */
static idx *first, *head, *sister, *parent, *nextActive, *orphans, *ts, *dist;
static double *rcap, *tr;
static char *sink;
static idx actFirst, actLast, nOrph, orphHead, orphTail, orphCap, timeNow;
#pragma omp threadprivate(first,head,sister,parent,nextActive,orphans,ts,dist,rcap,tr,sink)
#pragma omp threadprivate(actFirst,actLast,nOrph,orphHead,orphTail,orphCap,timeNow)

static void setActive(idx i)
{
  if (nextActive[i] >= 0) return;
  nextActive[i] = i;
  if (actLast >= 0) nextActive[actLast] = i; else actFirst = i;
  actLast = i;
}

static idx popActive(void)
{
  while (actFirst >= 0) {
    idx i = actFirst;
    actFirst = nextActive[i] == i ? -1 : nextActive[i];
    if (actFirst < 0) actLast = -1;
    nextActive[i] = -1;
    if (parent[i] != FREE) return i;
  }
  return -1;
}

static void pushOrphan(idx i)
{
  parent[i] = ORPHAN;
  orphans[orphTail] = i; orphTail = (orphTail + 1) % orphCap; nOrph++;
}

/* the parent of i is head[parent[i]]; in the source tree flow runs along sister[parent[i]] */
static void augment(idx meet)
{
  idx x, a;
  double f = rcap[meet];
  for (x = head[sister[meet]]; parent[x] != TERMINAL; x = head[parent[x]])
    if (rcap[sister[parent[x]]] < f) f = rcap[sister[parent[x]]];
  if (tr[x] < f) f = tr[x];
  for (x = head[meet]; parent[x] != TERMINAL; x = head[parent[x]])
    if (rcap[parent[x]] < f) f = rcap[parent[x]];
  if (-tr[x] < f) f = -tr[x];

  rcap[meet] -= f; rcap[sister[meet]] += f;
  for (x = head[sister[meet]]; parent[x] != TERMINAL; ) {
    a = parent[x];
    rcap[sister[a]] -= f; rcap[a] += f;
    if (rcap[sister[a]] == 0) pushOrphan(x);
    x = head[a];
  }
  tr[x] -= f;
  if (tr[x] == 0) pushOrphan(x);
  for (x = head[meet]; parent[x] != TERMINAL; ) {
    a = parent[x];
    rcap[a] -= f; rcap[sister[a]] += f;
    if (rcap[a] == 0) pushOrphan(x);
    x = head[a];
  }
  tr[x] += f;
  if (tr[x] == 0) pushOrphan(x);
}

static void adopt(idx i)
{
  char s = sink[i];
  idx a, j, x, d, best = FREE, dBest = INT32_MAX;

  /* a new parent j in the same tree whose path to the terminal holds no orphan */
  for (a = first[i]; a < first[i+1]; a++) {
    j = head[a];
    if (parent[j] == FREE || sink[j] != s || (s ? rcap[a] : rcap[sister[a]]) <= 0) continue;
    for (x = j, d = 0; ; x = head[parent[x]], d++) {
      if (ts[x] == timeNow) { d += dist[x]; break; }
      if (parent[x] == TERMINAL) { ts[x] = timeNow; dist[x] = 1; d++; break; }
      if (parent[x] < 0) { d = INT32_MAX; break; }
    }
    if (d == INT32_MAX) continue;
    if (d < dBest) { best = a; dBest = d; }
    for (x = j; ts[x] != timeNow; x = head[parent[x]]) { ts[x] = timeNow; dist[x] = d--; }
  }

  if (best != FREE) {
    parent[i] = best; ts[i] = timeNow; dist[i] = dBest + 1;
    return;
  }

  /* none: i leaves its tree, its children become orphans and its neighbours try again */
  for (a = first[i]; a < first[i+1]; a++) {
    j = head[a];
    if (parent[j] == FREE || sink[j] != s) continue;
    if ((s ? rcap[a] : rcap[sister[a]]) > 0) setActive(j);
    if (parent[j] >= 0 && head[parent[j]] == i) pushOrphan(j);
  }
  parent[i] = FREE;
}

/* the sink side of the minimum cut with unary q and edges ii -> jj of capacity w into move */
static void minCut(idx n, idx m, const double *q, const idx *ii, const idx *jj, const double *w,
  idx *deg, char *move)
{
  idx e, i, a, b;

  memset(first, 0, (n + 1) * sizeof(idx)); memset(deg, 0, n * sizeof(idx));
  for (e = 0; e < m; e++)
    if (w[e] > 0 && ii[e] != jj[e]) { first[ii[e]+1]++; first[jj[e]+1]++; }
  for (i = 0; i < n; i++) first[i+1] += first[i];
  for (e = 0; e < m; e++) {
    idx u = ii[e], v = jj[e];
    if (!(w[e] > 0) || u == v) continue;
    a = first[u] + deg[u]++; b = first[v] + deg[v]++;
    head[a] = v; rcap[a] = w[e]; sister[a] = b;
    head[b] = u; rcap[b] = 0; sister[b] = a;
  }

  orphCap = n + 1; actFirst = actLast = -1; nOrph = orphHead = orphTail = 0; timeNow = 0;
  for (i = 0; i < n; i++) {
    tr[i] = q[i]; nextActive[i] = -1; parent[i] = FREE; sink[i] = 0; ts[i] = 0; dist[i] = 0;
    if (q[i] != 0) { parent[i] = TERMINAL; sink[i] = q[i] < 0; dist[i] = 1; setActive(i); }
  }

  /* grow the trees from the active nodes, augment where they meet, adopt the orphans */
  i = -1;
  for (;;) {
    idx meet = -1;
    if (i < 0 || parent[i] == FREE) { i = popActive(); if (i < 0) break; }
    for (a = first[i]; a < first[i+1]; a++) {
      idx j = head[a];
      double c = sink[i] ? rcap[sister[a]] : rcap[a];
      if (c <= 0) continue;
      if (parent[j] == FREE) {
        sink[j] = sink[i]; parent[j] = sister[a]; ts[j] = ts[i]; dist[j] = dist[i] + 1;
        setActive(j);
      } else if (sink[j] != sink[i]) {
        meet = sink[i] ? sister[a] : a; break;
      } else if (ts[j] <= ts[i] && dist[j] > dist[i]) {
        parent[j] = sister[a]; ts[j] = ts[i]; dist[j] = dist[i] + 1;
      }
    }
    if (meet < 0) { i = -1; continue; }
    timeNow++;
    augment(meet);
    while (nOrph > 0) {
      idx o = orphans[orphHead]; orphHead = (orphHead + 1) % orphCap; nOrph--;
      adopt(o);
    }
  }

  for (i = 0; i < n; i++) move[i] = parent[i] == FREE || sink[i];
}

void mexFunction(int nlhs, mxArray *plhs[], int nrhs, const mxArray *prhs[])
{
  idx np, nE, nR, nm, nT, f, k, e, p, nMv, *cur, *pixPtr, *pix, *ePtr, *loc, maxN, maxE;
  double al, *L, *unary, *u, *rp, *re, *ei, *ej, *et, *W, *code, *Ecur, *Enew, *mvOut;
  mxLogical *fam, *better;
  char *moved; int noMemory = 0;

  if (nrhs != 13) mexErrMsgIdAndTxt("MTEX:expansionMoveC:nargin","13 inputs expected");
  for (k = 0; k < 13; k++)
    if (k != 1 && (!mxIsDouble(prhs[k]) || mxIsComplex(prhs[k]) || mxIsSparse(prhs[k])))
      mexErrMsgIdAndTxt("MTEX:expansionMoveC:type","input %d must be real full double",(int)k+1);
  if (!mxIsLogical(prhs[1])) mexErrMsgIdAndTxt("MTEX:expansionMoveC:type","fam must be logical");

  al = mxGetScalar(prhs[0]); fam = mxGetLogicals(prhs[1]); nR = (idx)mxGetNumberOfElements(prhs[1]);
  L = mxGetPr(prhs[2]); unary = mxGetPr(prhs[3]); u = mxGetPr(prhs[4]); rp = mxGetPr(prhs[5]);
  re = mxGetPr(prhs[6]); ei = mxGetPr(prhs[7]); ej = mxGetPr(prhs[8]); et = mxGetPr(prhs[9]);
  W = mxGetPr(prhs[10]); code = mxGetPr(prhs[11]); Ecur = mxGetPr(prhs[12]);
  np = (idx)mxGetNumberOfElements(prhs[2]); nE = (idx)mxGetNumberOfElements(prhs[6]);
  nm = (idx)mxGetM(prhs[11]); nT = (idx)mxGetM(prhs[10]);
  if (mxGetNumberOfElements(prhs[4]) != (size_t)np * nm || mxGetNumberOfElements(prhs[12]) != (size_t)nR)
    mexErrMsgIdAndTxt("MTEX:expansionMoveC:size","u must be np x nm and Ecur nR x 1");

  /* the pixels of every family in increasing order, the edge range of every family */
  pixPtr = mxCalloc(nR + 1, sizeof(idx)); pix = mxMalloc(np * sizeof(idx) + 1);
  ePtr = mxCalloc(nR + 1, sizeof(idx));
  for (p = 0; p < np; p++) {
    if (!(rp[p] >= 1 && rp[p] <= nR)) mexErrMsgIdAndTxt("MTEX:expansionMoveC:family","rp out of range");
    pixPtr[(idx)rp[p]]++;
  }
  for (f = 0; f < nR; f++) pixPtr[f+1] += pixPtr[f];
  cur = mxMalloc(nR * sizeof(idx) + 1); memcpy(cur, pixPtr, nR * sizeof(idx));
  for (p = 0; p < np; p++) pix[cur[(idx)rp[p] - 1]++] = p;
  mxFree(cur);
  for (e = 0; e < nE; e++) {
    if ((e > 0 && re[e] < re[e-1]) || !(re[e] >= 1 && re[e] <= nR))
      mexErrMsgIdAndTxt("MTEX:expansionMoveC:order","re must be nondecreasing families");
    ePtr[(idx)re[e]]++;
  }
  for (f = 0; f < nR; f++) ePtr[f+1] += ePtr[f];

  maxN = 0; maxE = 0;
  for (f = 0; f < nR; f++) if (fam[f]) {
    if (pixPtr[f+1] - pixPtr[f] > maxN) maxN = pixPtr[f+1] - pixPtr[f];
    if (ePtr[f+1] - ePtr[f] > maxE) maxE = ePtr[f+1] - ePtr[f];
  }
  loc = mxMalloc(np * sizeof(idx) + 1); moved = mxCalloc(np + 1, 1);

  plhs[1] = mxCreateLogicalMatrix(nR,1); better = mxGetLogicals(plhs[1]);
  plhs[2] = mxCreateDoubleMatrix(nR,1,mxREAL); Enew = mxGetPr(plhs[2]);

#define PRICE(li,lj,t) W[(t) - 1 + nT * (idx)code[(idx)(li) - 1 + nm * ((idx)(lj) - 1)]]

  #pragma omp parallel
  {
    /* the work arrays of this thread, in one block, the doubles first */
    size_t n8 = 3 * (size_t)maxN + 3 * (size_t)maxE, n4 = 7 * (size_t)maxN + 2 + 6 * (size_t)maxE;
    double *q = malloc(n8 * sizeof(double) + n4 * sizeof(idx) + 2 * (size_t)maxN + 1), *acc, *w;
    idx *deg, *ii, *jj, g;
    char *move;
    if (!q) {
      #pragma omp critical
      noMemory = 1;
    } else {
      acc = q + maxN; tr = acc + maxN; w = tr + maxN; rcap = w + maxE;
      deg = (idx *)(rcap + 2 * (size_t)maxE); parent = deg + maxN; nextActive = parent + maxN; ts = nextActive + maxN;
      dist = ts + maxN; first = dist + maxN; orphans = first + maxN + 1; ii = orphans + maxN + 1; jj = ii + maxE;
      head = jj + maxE; sister = head + 2 * (size_t)maxE; sink = (char *)(sister + 2 * (size_t)maxE); move = sink + maxN;
    }

    #pragma omp for schedule(dynamic)
    for (g = 0; g < nR; g++) {
      idx n, m, k, e, p, p0 = pixPtr[g], e0 = ePtr[g];
      double Eu = 0, Eb = 0;
      if (!fam[g] || !q) continue;
      n = pixPtr[g+1] - p0; m = ePtr[g+1] - e0;

      /* q = u(p,al) - unary(p) + sum over the edges leaving p of C - A - sum over those entering p of C */
      for (k = 0; k < n; k++) { loc[pix[p0+k]] = k; q[k] = 0; acc[k] = 0; }
      for (e = 0; e < m; e++) {
        idx a = (idx)ei[e0+e] - 1, b = (idx)ej[e0+e] - 1, t = (idx)et[e0+e];
        double A = PRICE(L[a],L[b],t), B = PRICE(L[a],al,t), C = PRICE(al,L[b],t), x = B + C - A;
        ii[e] = loc[a]; jj[e] = loc[b];
        q[ii[e]] += C - A; acc[jj[e]] += C;
        w[e] = x > 0 ? x : 0;
      }
      for (k = 0; k < n; k++) {
        p = pix[p0+k];
        q[k] = u[p + np * ((idx)al - 1)] - unary[p] + q[k] - acc[k];
      }

      minCut(n, m, q, ii, jj, w, deg, move);

      /* the energy of the family with the move */
      for (k = 0; k < n; k++) {
        p = pix[p0+k];
        Eu += u[p + np * ((move[k] ? (idx)al : (idx)L[p]) - 1)];
      }
      for (e = 0; e < m; e++) {
        idx a = (idx)ei[e0+e] - 1, b = (idx)ej[e0+e] - 1;
        Eb += PRICE(move[ii[e]] ? al : L[a], move[jj[e]] ? al : L[b], (idx)et[e0+e]);
      }
      Enew[g] = Eu + Eb;
      better[g] = Enew[g] < Ecur[g] - 1e-9;
      if (better[g]) for (k = 0; k < n; k++) moved[pix[p0+k]] = move[k];
    }
    free(q);
  }
  if (noMemory) mexErrMsgIdAndTxt("MTEX:expansionMoveC:memory","out of memory");

  nMv = 0; for (p = 0; p < np; p++) nMv += moved[p];
  plhs[0] = mxCreateDoubleMatrix(nMv,1,mxREAL); mvOut = mxGetPr(plhs[0]);
  for (k = p = 0; p < np; p++) if (moved[p]) mvOut[k++] = p + 1;

  mxFree(pixPtr); mxFree(pix); mxFree(ePtr); mxFree(loc); mxFree(moved);
}
