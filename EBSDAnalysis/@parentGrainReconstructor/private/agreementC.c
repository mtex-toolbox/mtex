/*
 * agreementC - how well the candidates of neighbouring grains agree, for calcParentFromNeighborEnergy
 *
 *   [i,j,k] = agreementC(Q,pairs,len,dir,S,T,ax,sigma,twinWeight,traceTol)
 *
 * Input
 *  Q          - 4 x nv x n, the candidates of every grain, quaternions, NaN where a grain has fewer
 *  pairs      - np x 2, neighbouring grains
 *  len, dir   - np x 1, length and direction of their common boundary
 *  S          - 4 x ns, the symmetries
 *  T, ax      - 4 x nt and 3 x nt, the twins and the normals of their twin planes
 *  sigma      - tolerance, only what lies within 3 sigma is returned
 *  twinWeight - the weight of an agreement across a twin boundary
 *  traceTol   - largest angle between the boundary and the trace of the twin plane
 *
 * Output
 *  i, j - candidate u of grain g is number g + n (u-1)
 *  k    - len exp(-w^2 / sigma^2), w the angle between the candidates u of the first and v of the
 *         second grain, and twinWeight times that between a candidate and the twin of another where
 *         the twin plane is inclined by 25 degree or more to the section and its trace is the boundary
 *
 * The candidates of a grain are its first one times rotations W(:,u) all grains share, so
 * |Q(:,u,a) t . Q(:,v,b) s| = |inv(Q(:,1,b)) Q(:,1,a) . W(:,v) s inv(t) inv(W(:,u))|, and what is close
 * for a pair are the neighbours of one rotation in a table of nv nv ns (nt+1) rotations, which is
 * sorted into the cells of a grid. The angles are computed from the candidates themselves; a pair
 * whose candidates are not of this form is compared with every entry of the table.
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

/* r = inv(p) q */
static void quotient(const double *p, const double *q, double *r)
{
  double b[4];
  b[0] = p[0]; b[1] = -p[1]; b[2] = -p[2]; b[3] = -p[3];
  hamilton(b, q, r);
}

static double absDot(const double *a, const double *b)
{
  return fabs(fma(a[3],b[3],fma(a[2],b[2],fma(a[1],b[1],a[0]*b[0]))));
}

static int ascending(const void *a, const void *b)
{
  int x = *(const int *)a, y = *(const int *)b;
  return (x > y) - (x < y);
}

/* the cell of the grid of nc cells per axis over [-1,1] a coordinate lies in */
static int cellOf(double x, int nc)
{
  int i = (int)((x + 1) * nc / 2);
  return i < 0 ? 0 : i > nc - 1 ? nc - 1 : i;
}

/* the vector v turned by the quaternion q */
static void turn(const double *q, const double *v, double *r)
{
  double c[3];
  c[0] = q[2]*v[2] - q[3]*v[1]; c[1] = q[3]*v[0] - q[1]*v[2]; c[2] = q[1]*v[1] - q[2]*v[0];
  r[0] = v[0] + 2*(q[0]*c[0] + q[2]*c[2] - q[3]*c[1]);
  r[1] = v[1] + 2*(q[0]*c[1] + q[3]*c[0] - q[1]*c[2]);
  r[2] = v[2] + 2*(q[0]*c[2] + q[1]*c[1] - q[2]*c[0]);
}

/* whether the twin plane of normal ax of the candidates p and q is steep and its trace runs along the
   direction dir, its normal the mean of what the two candidates give */
static int onTrace(const double *p, const double *q, const double *ax, double dir, double traceTol)
{
  const double pi = 3.14159265358979323846;
  double n1[3], n2[3], x, y, d;
  turn(p, ax, n1); turn(q, ax, n2);
  d = n1[0]*n2[0] + n1[1]*n2[1] + n1[2]*n2[2]; d = (d > 0) - (d < 0);
  x = (n1[0] + d*n2[0]) / 2; y = (n1[1] + d*n2[1]) / 2;
  d = atan2(x, -y) - dir + pi/2;
  return fabs(d - floor(d/pi)*pi - pi/2) <= traceTol && sqrt(x*x + y*y) >= sin(25*pi/180);
}

static mxArray *column(const double *v, size_t n)
{
  mxArray *a = mxCreateDoubleMatrix(n, 1, mxREAL); size_t i; double *p = mxGetPr(a);
  for (i = 0; i < n; i++) p[i] = v[i];
  return a;
}

void mexFunction(int nlhs, mxArray *plhs[], int nrhs, const mxArray *prhs[])
{
  const double *Q, *pairs, *len, *dir, *S, *T, *ax;
  double sigma, twinWeight, traceTol, c, low, *W, *tab, *M, *out[3], q[4], a[4], b[4], bb[4];
  int nv, ng, np, ns, nt, nT, nc, e, g, m, u, v, s, i, j, n, i0, i1, i2, lo[4], hi[4], *id, *start, *hit, *cell;
  size_t nOut = 0, cap = 1024; char *shared;

  if (nrhs != 10) mexErrMsgIdAndTxt("MTEX:agreementC:nargin","10 inputs expected");
  for (i = 0; i < 10; i++)
    if (!mxIsDouble(prhs[i]) || mxIsComplex(prhs[i]) || mxIsSparse(prhs[i]))
      mexErrMsgIdAndTxt("MTEX:agreementC:type","input %d must be real full double",i+1);
  nv = mxGetNumberOfDimensions(prhs[0]) > 1 ? (int)mxGetDimensions(prhs[0])[1] : 1;
  ng = (int)(mxGetNumberOfElements(prhs[0]) / (4 * (size_t)(nv > 0 ? nv : 1)));
  np = (int)mxGetM(prhs[1]); ns = (int)mxGetN(prhs[4]); nt = (int)mxGetN(prhs[5]);
  if (mxGetM(prhs[0]) != 4 || nv < 1 || mxGetN(prhs[1]) != 2 || mxGetNumberOfElements(prhs[2]) != np || mxGetNumberOfElements(prhs[3]) != np ||
      mxGetM(prhs[4]) != 4 || (nt > 0 && (mxGetM(prhs[5]) != 4 || mxGetM(prhs[6]) != 3 || mxGetN(prhs[6]) != nt)))
    mexErrMsgIdAndTxt("MTEX:agreementC:size","Q must be 4 x nv x n, pairs np x 2, S and T 4 x n, ax 3 x n");
  Q = mxGetPr(prhs[0]); pairs = mxGetPr(prhs[1]); len = mxGetPr(prhs[2]); dir = mxGetPr(prhs[3]);
  S = mxGetPr(prhs[4]); T = mxGetPr(prhs[5]); ax = mxGetPr(prhs[6]);
  sigma = mxGetScalar(prhs[7]); twinWeight = mxGetScalar(prhs[8]); traceTol = mxGetScalar(prhs[9]);
  for (e = 0; e < 2*np; e++)
    if (!(pairs[e] >= 1 && pairs[e] <= ng)) mexErrMsgIdAndTxt("MTEX:agreementC:range","pairs must lie in 1..n");
  c = cos(1.5*sigma);

  /* the rotations between the candidates, from the first grain that has all of them, and whether
     the candidates of a grain are the first one times these, or that one alone */
  W = mxCalloc(4 * (size_t)nv, sizeof(double)); W[0] = 1; shared = mxMalloc((size_t)ng + 1);
  for (g = 0; g < ng && mxIsNaN(Q[4*(size_t)nv*(g+1) - 1]); g++);
  for (u = 1; u < nv && g < ng; u++) quotient(Q + 4*(size_t)nv*g, Q + 4*((size_t)nv*g + u), W + 4*u);
  for (g = 0; g < ng; g++) {
    const double *p = Q + 4*(size_t)nv*g;
    shared[g] = 1;
    for (u = 1; u < nv && shared[g]; u++) { hamilton(p, W + 4*u, q); shared[g] = !(absDot(q, p + 4*u) < 1 - 1e-12); }
  }

  /* the table, both signs of every rotation, by cell; a cell is at least as wide as the chord of c */
  low = c - 1e-9;
  nc = (int)(2 / sqrt(2 - 2*low > 1e-12 ? 2 - 2*low : 1e-12)); nc = nc < 1 ? 1 : nc > 24 ? 24 : nc;
  nT = nv*nv*ns*(nt+1);
  M = mxMalloc(4 * (size_t)nT * sizeof(double) + 1); tab = mxMalloc(8 * (size_t)nT * sizeof(double) + 1);
  id = mxMalloc(2 * (size_t)nT * sizeof(int) + 1); cell = mxMalloc(2 * (size_t)nT * sizeof(int) + 1);
  hit = mxMalloc(2 * (size_t)nT * sizeof(int) + 1); start = mxCalloc((size_t)nc*nc*nc*nc + 1, sizeof(int));
  for (j = m = 0; m <= nt; m++) for (v = 0; v < nv; v++) for (u = 0; u < nv; u++) for (s = 0; s < ns; s++, j++) {
    hamilton(W + 4*v, S + 4*s, a);
    for (i = 0; i < 4; i++) q[i] = W[4*u + i];
    if (m > 0) hamilton(W + 4*u, T + 4*(m-1), q);
    q[1] = -q[1]; q[2] = -q[2]; q[3] = -q[3];
    hamilton(a, q, M + 4*(size_t)j);
  }
  for (j = 0; j < 2*nT; j++) {
    for (cell[j] = i = 0; i < 4; i++) cell[j] = cell[j]*nc + cellOf(j < nT ? M[4*j+i] : -M[4*(j-nT)+i], nc);
    start[cell[j]]++;
  }
  for (n = j = 0; j <= nc*nc*nc*nc; j++) { i = start[j]; start[j] = n; n += i; }
  for (j = 0; j < 2*nT; j++) {
    n = start[cell[j]]++; id[n] = j % nT;
    for (i = 0; i < 4; i++) tab[4*n+i] = j < nT ? M[4*j+i] : -M[4*(j-nT)+i];
  }
  for (j = nc*nc*nc*nc; j > 0; j--) start[j] = start[j-1];
  start[0] = 0;

  for (i = 0; i < 3; i++) out[i] = mxMalloc(cap * sizeof(double));
  for (e = 0; e < np; e++) {
    const double *p1 = Q + 4*(size_t)nv*((size_t)pairs[e] - 1), *p2 = Q + 4*(size_t)nv*((size_t)pairs[np + e] - 1);
    n = 0; quotient(p2, p1, q);
    if (mxIsNaN(q[0])) continue;
    if (shared[(size_t)pairs[e] - 1] && shared[(size_t)pairs[np + e] - 1]) {
      for (i = 0; i < 4; i++) { j = cellOf(q[i], nc); lo[i] = j > 0 ? j-1 : 0; hi[i] = j < nc-1 ? j+1 : nc-1; }
      for (i0 = lo[0]; i0 <= hi[0]; i0++) for (i1 = lo[1]; i1 <= hi[1]; i1++) for (i2 = lo[2]; i2 <= hi[2]; i2++) {
        i = ((i0*nc + i1)*nc + i2)*nc;
        for (j = start[i + lo[3]]; j < start[i + hi[3] + 1]; j++)
          if (q[0]*tab[4*j] + q[1]*tab[4*j+1] + q[2]*tab[4*j+2] + q[3]*tab[4*j+3] > low) hit[n++] = id[j];
      }
      qsort(hit, n, sizeof(int), ascending);
    } else
      for (; n < nT; n++) hit[n] = n;
    /* the hits by twin, v, u and s: the closest s of every u, v */
    for (j = 0; j < n; ) {
      double x = -1, y; int k = hit[j] / ns;
      m = k / (nv*nv); v = k / nv % nv; u = k % nv;
      for (i = 0; i < 4; i++) a[i] = p1[4*u + i];
      if (m > 0) hamilton(p1 + 4*u, T + 4*(m-1), a);
      for (; j < n && hit[j] / ns == k; j++) {
        hamilton(p2 + 4*v, S + 4*(hit[j] % ns), b); y = absDot(a, b);
        if (y > x) { x = y; for (i = 0; i < 4; i++) bb[i] = b[i]; }
      }
      if (!(x > c) || (m > 0 && !onTrace(p1 + 4*u, bb, ax + 3*(m-1), dir[e], traceTol))) continue;
      if (nOut == cap) { cap *= 2; for (i = 0; i < 3; i++) out[i] = mxRealloc(out[i], cap * sizeof(double)); }
      y = 2*acos(x < 1 ? x : 1)/sigma;
      out[0][nOut] = pairs[e] + (double)ng*u; out[1][nOut] = pairs[np + e] + (double)ng*v;
      out[2][nOut++] = (m > 0 ? twinWeight : 1) * len[e] * exp(-y*y);
    }
  }

  for (i = 0; i < 3; i++) { plhs[i] = column(out[i], nOut); mxFree(out[i]); }
  mxFree(W); mxFree(shared); mxFree(M); mxFree(tab); mxFree(id); mxFree(cell); mxFree(hit); mxFree(start);
}
