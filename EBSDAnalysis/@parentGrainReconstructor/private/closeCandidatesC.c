/*
 * closeCandidatesC - the close candidates of neighbouring grains, for calcParentFromNeighborEnergy
 *
 *   [k,X,sx] = closeCandidatesC(P1,P2,S,T,c)
 *
 * Input
 *  P1, P2 - 4 x nv x nr, the candidates of the first and of the second grain of every pair, quaternions
 *  S      - 4 x ns, the symmetries
 *  T      - 4 x nt, the twins
 *  c      - threshold
 *
 * Output
 *  k, X, sx - 1 x (nt+1) cells, the first without a twin, then one per twin t: the linear indices k
 *             into nv x nv x nr of the candidates u of the first and v of the second grain of pair e
 *             where X = max over s of |P1(:,u,e) t . P2(:,v,e) s| > c, X and the first s of the maximum
 *
 * The products are those of calcParentFromNeighborEnergy>hamilton, from left to right, and every dot product
 * is the chain of fused multiply-adds from the first coordinate to the last, which is what MKL computes
 * for pagemtimes of these pages where nv fills its kernel; calcParentFromNeighborEnergy uses closeCandidatesC
 * only where it found the same numbers as pagemtimes.
 */

#if defined(__clang__)
#pragma clang fp contract(off)
#elif defined(__GNUC__)
#pragma GCC optimize ("O3", "fp-contract=off")
#elif defined(_MSC_VER)
#pragma fp_contract (off)
#endif

#include "mex.h"
#include <math.h>
#include <stdlib.h>

static void hamilton(const double *p, const double *q, double *r)
{
  r[0] = p[0]*q[0] - p[1]*q[1] - p[2]*q[2] - p[3]*q[3];
  r[1] = p[0]*q[1] + p[1]*q[0] + p[2]*q[3] - p[3]*q[2];
  r[2] = p[0]*q[2] - p[1]*q[3] + p[2]*q[0] + p[3]*q[1];
  r[3] = p[0]*q[3] + p[1]*q[2] - p[2]*q[1] + p[3]*q[0];
}

/* for every u, v the largest |a_u . b_vs| over s and its first s, a and b by coordinate, 4 x nv and 4 x nv x ns */
#define BEST_BODY \
  for (v = 0; v < nv; v++) { \
    const double *b0 = B + v*ns, *b1 = b0 + nv*ns, *b2 = b1 + nv*ns, *b3 = b2 + nv*ns; \
    for (u = 0; u < nv; u++) { \
      const double a0 = A[u], a1 = A[nv + u], a2 = A[2*nv + u], a3 = A[3*nv + u]; double m0 = -1, m1 = -1, m2 = -1, m3 = -1; \
      for (s = 0; s < ns; s++) D[s] = fabs(fma(a3,b3[s],fma(a2,b2[s],fma(a1,b1[s],a0*b0[s])))); \
      for (s = 0; s + 3 < ns; s += 4) { \
        m0 = D[s] > m0 ? D[s] : m0; m1 = D[s+1] > m1 ? D[s+1] : m1; \
        m2 = D[s+2] > m2 ? D[s+2] : m2; m3 = D[s+3] > m3 ? D[s+3] : m3; \
      } \
      for (; s < ns; s++) m0 = D[s] > m0 ? D[s] : m0; \
      m0 = m1 > m0 ? m1 : m0; m2 = m3 > m2 ? m3 : m2; m0 = m2 > m0 ? m2 : m0; \
      for (s = 0; s < ns && D[s] != m0; s++); \
      X[u + nv*v] = m0; SX[u + nv*v] = s; \
    } \
  }

static void bestPlain(int nv, int ns, const double *A, const double *B, double *D, double *X, double *SX)
{
  int u, v, s;
  BEST_BODY
}

#if (defined(__GNUC__) || defined(__clang__)) && defined(__x86_64__)
__attribute__((target("avx2,fma"))) static void bestFMA(int nv, int ns, const double *A, const double *B, double *D, double *X, double *SX)
{
  int u, v, s;
  BEST_BODY
}
#endif

typedef struct { double *k, *x, *s; size_t n, cap; } list;

static void add(list *L, double k, double x, double s)
{
  if (L->n == L->cap) {
    L->cap = L->cap ? 2*L->cap : 1024;
    L->k = mxRealloc(L->k, L->cap*sizeof(double)); L->x = mxRealloc(L->x, L->cap*sizeof(double));
    L->s = mxRealloc(L->s, L->cap*sizeof(double));
  }
  L->k[L->n] = k; L->x[L->n] = x; L->s[L->n] = s; L->n++;
}

static mxArray *column(const double *v, size_t n)
{
  mxArray *a = mxCreateDoubleMatrix(n, 1, mxREAL); size_t i; double *p = mxGetPr(a);
  for (i = 0; i < n; i++) p[i] = v[i];
  return a;
}

void mexFunction(int nlhs, mxArray *plhs[], int nrhs, const mxArray *prhs[])
{
  const double *P1, *P2, *S, *T; double c, *A, *B, *D, *X, *SX, q[4];
  int nv, nr, ns, nt, e, m, u, v, s, i;
  const mwSize *d;
  list *L;
  void (*best)(int, int, const double *, const double *, double *, double *, double *) = bestPlain;

  if (nrhs != 5) mexErrMsgIdAndTxt("MTEX:closeCandidatesC:nargin","5 inputs expected");
  for (i = 0; i < 5; i++)
    if (!mxIsDouble(prhs[i]) || mxIsComplex(prhs[i]) || mxIsSparse(prhs[i]))
      mexErrMsgIdAndTxt("MTEX:closeCandidatesC:type","input %d must be real full double",i+1);
  d = mxGetDimensions(prhs[0]);
  nv = mxGetNumberOfDimensions(prhs[0]) > 1 ? (int)d[1] : 1;
  nr = (int)(mxGetNumberOfElements(prhs[0]) / (4 * (size_t)(nv > 0 ? nv : 1)));
  ns = (int)mxGetN(prhs[2]); nt = (int)mxGetN(prhs[3]);
  if (mxGetM(prhs[0]) != 4 || mxGetNumberOfElements(prhs[1]) != mxGetNumberOfElements(prhs[0]) ||
      mxGetM(prhs[2]) != 4 || (nt > 0 && mxGetM(prhs[3]) != 4))
    mexErrMsgIdAndTxt("MTEX:closeCandidatesC:size","P1, P2 must be 4 x nv x nr, S and T 4 x n");
  P1 = mxGetPr(prhs[0]); P2 = mxGetPr(prhs[1]); S = mxGetPr(prhs[2]); T = mxGetPr(prhs[3]);
  c = mxGetScalar(prhs[4]);

#if (defined(__GNUC__) || defined(__clang__)) && defined(__x86_64__)
  if (__builtin_cpu_supports("avx2") && __builtin_cpu_supports("fma")) best = bestFMA;
#endif

  A = mxMalloc(4 * (size_t)nv * sizeof(double) + 1); B = mxMalloc(4 * (size_t)nv * ns * sizeof(double) + 1);
  X = mxMalloc((size_t)nv * nv * sizeof(double) + 1); SX = mxMalloc((size_t)nv * nv * sizeof(double) + 1);
  D = mxMalloc((size_t)ns * sizeof(double) + 1);
  L = mxCalloc(nt + 1, sizeof(list));

  for (e = 0; e < nr; e++) {
    const double *p1 = P1 + 4*(size_t)nv*e, *p2 = P2 + 4*(size_t)nv*e;
    /* the candidates of the second grain times every symmetry, by coordinate */
    for (s = 0; s < ns; s++) for (v = 0; v < nv; v++) {
      hamilton(p2 + 4*v, S + 4*s, q);
      for (i = 0; i < 4; i++) B[v*ns + s + (size_t)i*nv*ns] = q[i];
    }
    for (m = 0; m <= nt; m++) {
      for (u = 0; u < nv; u++) {
        if (m == 0) for (i = 0; i < 4; i++) q[i] = p1[4*u + i];
        else hamilton(p1 + 4*u, T + 4*(m-1), q);
        for (i = 0; i < 4; i++) A[i*nv + u] = q[i];
      }
      best(nv, ns, A, B, D, X, SX);
      for (i = 0; i < nv*nv; i++)
        if (X[i] > c) add(L + m, 1.0 + i + (double)nv*nv*e, X[i], 1.0 + SX[i]);
    }
  }

  for (i = 0; i < 3; i++) plhs[i] = mxCreateCellMatrix(1, nt + 1);
  for (m = 0; m <= nt; m++) {
    mxSetCell(plhs[0], m, column(L[m].k, L[m].n)); mxSetCell(plhs[1], m, column(L[m].x, L[m].n));
    mxSetCell(plhs[2], m, column(L[m].s, L[m].n));
    mxFree(L[m].k); mxFree(L[m].x); mxFree(L[m].s);
  }
  mxFree(L); mxFree(A); mxFree(B); mxFree(X); mxFree(SX); mxFree(D);
}
