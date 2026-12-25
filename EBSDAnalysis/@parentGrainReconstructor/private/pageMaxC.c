/*
 * pageMaxC - the largest |dot| of the columns of two pages of 4-vectors, for energyModel
 *
 *   V = pageMaxC(a,b)
 *   D = pageMaxC(A,ia,B,ib,F,w)
 *   j = pageMaxC(A,ia,B,ib,F,0)
 *
 * Input
 *  a, b   - 4 x M, 4 x N
 *  A, B   - 4 x M x *, 4 x N x *, the pages
 *  ia, ib - the pages of A and B of every product, from 1
 *  F      - M x N, the formula of the dot product at every position of a page, 1 to 9 as below
 *  w      - group width, a divisor of N
 *
 * Output
 *  V - M x N x 9, the dot products of the columns of a and b by every formula
 *  D - numel(ia) x N/w, per product e the largest |A(:,r,ia(e)) . B(:,c,ib(e))| over the rows r and the
 *      columns c of each group of w consecutive columns
 *  j - 1 x numel(ia), per product the linear index into M x N of the largest, the first of equal ones
 *
 * As max, both ignore NaN and give NaN, and index 1, only where all are NaN. With the formula of every
 * position that pagemtimes takes on this machine, D and j are those of max(abs(pagemtimes(A,'transpose',
 * B,'none'))), which energyModel>formulas finds by comparing V with pagemtimes.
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

#define NF 9
#if defined(_MSC_VER)
#define RESTRICT __restrict
#else
#define RESTRICT restrict
#endif

/* the dot product of x and y by formula f */
#define DOT_BODY \
  switch (f) { \
    case 1: return ((x0*y0 + x1*y1) + x2*y2) + x3*y3; \
    case 2: return fma(x3,y3,fma(x2,y2,fma(x1,y1,x0*y0))); \
    case 3: return fma(x0,y0,fma(x1,y1,fma(x2,y2,x3*y3))); \
    case 4: return fma(x1,y1,x0*y0) + fma(x3,y3,x2*y2); \
    case 5: return fma(x2,y2,x0*y0) + fma(x3,y3,x1*y1); \
    case 6: return (x0*y0 + x2*y2) + (x1*y1 + x3*y3); \
    case 7: return (x0*y0 + x1*y1) + (x2*y2 + x3*y3); \
    case 8: return fma(x1,y1,x0*y0) + (x2*y2 + x3*y3); \
    default: return (x0*y0 + x1*y1) + fma(x3,y3,x2*y2); \
  }

/* the |dot| of every row r of the page by coordinate a0..a3 with the column y into d, one formula f for
   the column or by the formulas Fc of its rows where f = 0 */
#define ROWS(EXPR) for (r = 0; r < M; r++) d[r] = fabs(EXPR); break;
#define COLUMN_BODY(DOT) \
  const double y0 = y[0], y1 = y[1], y2 = y[2], y3 = y[3]; \
  switch (f) { \
    case 1: ROWS(((a0[r]*y0 + a1[r]*y1) + a2[r]*y2) + a3[r]*y3) \
    case 2: ROWS(fma(a3[r],y3,fma(a2[r],y2,fma(a1[r],y1,a0[r]*y0)))) \
    case 3: ROWS(fma(a0[r],y0,fma(a1[r],y1,fma(a2[r],y2,a3[r]*y3)))) \
    case 4: ROWS(fma(a1[r],y1,a0[r]*y0) + fma(a3[r],y3,a2[r]*y2)) \
    case 5: ROWS(fma(a2[r],y2,a0[r]*y0) + fma(a3[r],y3,a1[r]*y1)) \
    case 6: ROWS((a0[r]*y0 + a2[r]*y2) + (a1[r]*y1 + a3[r]*y3)) \
    case 7: ROWS((a0[r]*y0 + a1[r]*y1) + (a2[r]*y2 + a3[r]*y3)) \
    case 8: ROWS(fma(a1[r],y1,a0[r]*y0) + (a2[r]*y2 + a3[r]*y3)) \
    case 9: ROWS((a0[r]*y0 + a1[r]*y1) + fma(a3[r],y3,a2[r]*y2)) \
    default: ROWS(DOT(Fc[r],a0[r],a1[r],a2[r],a3[r],y0,y1,y2,y3)) \
  }

/* per product the largest |dot| of each group of w columns, or with w = 0 the position of the largest;
   fc the formula of every column, 0 where it varies along the column */
#define PAGES_BODY(COLUMN) \
  for (e = 0; e < n; e++) { \
    const double *pa = A + 4*M*ia[e], *b = B + 4*N*ib[e]; \
    double best = -1; mwSize at = 0; \
    for (r = 0; r < M; r++) { a0[r] = pa[4*r]; a1[r] = pa[4*r+1]; a2[r] = pa[4*r+2]; a3[r] = pa[4*r+3]; } \
    for (c = 0, k = 0, g = 0; c < N; c++) { \
      COLUMN(fc[c],F + M*c,M,a0,a1,a2,a3,b + 4*c,d); \
      if (w == 0) { \
        for (r = 0; r < M; r++) if (d[r] > best) { best = d[r]; at = r + M*c; } \
        continue; \
      } \
      if (k == 0) for (r = 0; r < M; r++) m[r] = -1; \
      for (r = 0; r < M; r++) m[r] = d[r] > m[r] ? d[r] : m[r]; \
      if (++k == w) { \
        for (r = 0; r < M; r++) best = m[r] > best ? m[r] : best; \
        out[e + n*g++] = best < 0 ? NAN : best; best = -1; k = 0; \
      } \
    } \
    if (w == 0) out[e] = at + 1; \
  }

#define KERNELS(ATTR,SUFFIX) \
  ATTR static inline double dot##SUFFIX(int f, double x0, double x1, double x2, double x3, \
    double y0, double y1, double y2, double y3) { DOT_BODY } \
  ATTR static void column##SUFFIX(int f, const unsigned char *Fc, mwSize M, const double *RESTRICT a0, \
    const double *RESTRICT a1, const double *RESTRICT a2, const double *RESTRICT a3, const double *RESTRICT y, \
    double *RESTRICT d) { mwSize r; COLUMN_BODY(dot##SUFFIX) } \
  ATTR static void pages##SUFFIX(const double *A, const double *B, const mwSize *ia, const mwSize *ib, \
    const unsigned char *F, const unsigned char *fc, mwSize M, mwSize N, mwSize n, mwSize w, double *a0, \
    double *a1, double *a2, double *a3, double *d, double *m, double *out) \
  { mwSize e, r, c, k, g; PAGES_BODY(column##SUFFIX) }

KERNELS(,Plain)
#if (defined(__GNUC__) || defined(__clang__)) && defined(__x86_64__)
#define HAS_FMA_PATH 1
KERNELS(__attribute__((target("fma"))),FMA)
#endif

static void checkReal(const mxArray *x, const char *name)
{
  if (!mxIsDouble(x) || mxIsComplex(x) || mxIsSparse(x)) mexErrMsgIdAndTxt("pageMaxC:input","%s must be real full double.",name);
}

/* the page indices from 1 as offsets, checked against the number of pages */
static mwSize *pageIndex(const mxArray *x, mwSize pages, const char *name)
{
  mwSize i, n = mxGetNumberOfElements(x), *k;
  const double *v = mxGetPr(x);
  checkReal(x,name);
  k = (mwSize *) mxMalloc((n > 0 ? n : 1) * sizeof(mwSize));
  for (i = 0; i < n; i++) {
    if (!(v[i] >= 1 && v[i] <= pages && v[i] == floor(v[i]))) mexErrMsgIdAndTxt("pageMaxC:input","%s must index the pages.",name);
    k[i] = (mwSize) v[i] - 1;
  }
  return k;
}

static mwSize pagesOf(const mxArray *x)
{
  const mwSize *d = mxGetDimensions(x);
  return mxGetNumberOfDimensions(x) > 2 ? d[2] : (mxGetNumberOfElements(x) > 0 ? 1 : 0);
}

void mexFunction(int nlhs, mxArray *plhs[], int nrhs, const mxArray *prhs[])
{
  mwSize M, N, n, w, i, j;
  unsigned char *F, *fc;
  mwSize *ia, *ib;
  const double *Fd;
  double *out, *s;
  int hasFMA = 0;

  if (nrhs != 2 && nrhs != 6) mexErrMsgIdAndTxt("pageMaxC:nrhs","Two or six inputs required.");
  checkReal(prhs[0],"A"); checkReal(prhs[nrhs == 2 ? 1 : 2],"B");
  if (mxGetM(prhs[0]) != 4 || mxGetM(prhs[nrhs == 2 ? 1 : 2]) != 4) mexErrMsgIdAndTxt("pageMaxC:input","A and B must have 4 rows.");
  M = mxGetDimensions(prhs[0])[1]; N = mxGetDimensions(prhs[nrhs == 2 ? 1 : 2])[1];
#ifdef HAS_FMA_PATH
  hasFMA = __builtin_cpu_supports("fma");
#endif

  if (nrhs == 2) {
    mwSize dims[3]; double *V; const double *a = mxGetPr(prhs[0]), *b = mxGetPr(prhs[1]); int f;
    dims[0] = M; dims[1] = N; dims[2] = NF;
    plhs[0] = mxCreateNumericArray(3,dims,mxDOUBLE_CLASS,mxREAL); V = mxGetPr(plhs[0]);
    for (f = 1; f <= NF; f++) for (j = 0; j < N; j++) for (i = 0; i < M; i++) {
      const double *x = a + 4*i, *y = b + 4*j;
#ifdef HAS_FMA_PATH
      if (hasFMA) { V[i + M*j + M*N*(f-1)] = dotFMA(f,x[0],x[1],x[2],x[3],y[0],y[1],y[2],y[3]); continue; }
#endif
      V[i + M*j + M*N*(f-1)] = dotPlain(f,x[0],x[1],x[2],x[3],y[0],y[1],y[2],y[3]);
    }
    return;
  }

  ia = pageIndex(prhs[1],pagesOf(prhs[0]),"ia"); ib = pageIndex(prhs[3],pagesOf(prhs[2]),"ib");
  n = mxGetNumberOfElements(prhs[1]);
  if (mxGetNumberOfElements(prhs[3]) != n) mexErrMsgIdAndTxt("pageMaxC:input","ia and ib must have the same length.");
  checkReal(prhs[4],"F");
  if (mxGetM(prhs[4]) != M || mxGetN(prhs[4]) != N) mexErrMsgIdAndTxt("pageMaxC:input","F must be M x N.");
  Fd = mxGetPr(prhs[4]); F = (unsigned char *) mxMalloc((M*N > 0 ? M*N : 1));
  for (i = 0; i < M*N; i++) {
    if (!(Fd[i] >= 1 && Fd[i] <= NF && Fd[i] == floor(Fd[i]))) mexErrMsgIdAndTxt("pageMaxC:input","F must hold formulas 1 to %d.",NF);
    F[i] = (unsigned char) Fd[i];
  }
  w = (mwSize) mxGetScalar(prhs[5]);
  if (w > 0 && N % w != 0) mexErrMsgIdAndTxt("pageMaxC:input","w must divide the columns of B.");
  if (M*N == 0) mexErrMsgIdAndTxt("pageMaxC:input","The pages must not be empty.");

  fc = (unsigned char *) mxMalloc(N);
  for (j = 0; j < N; j++) for (fc[j] = F[M*j], i = 1; i < M; i++) if (F[i + M*j] != fc[j]) fc[j] = 0;
  s = (double *) mxMalloc(6*M*sizeof(double));

  plhs[0] = w > 0 ? mxCreateDoubleMatrix(n,N/w,mxREAL) : mxCreateDoubleMatrix(1,n,mxREAL);
  out = mxGetPr(plhs[0]);
#ifdef HAS_FMA_PATH
  if (hasFMA) pagesFMA(mxGetPr(prhs[0]),mxGetPr(prhs[2]),ia,ib,F,fc,M,N,n,w,s,s + M,s + 2*M,s + 3*M,s + 4*M,s + 5*M,out);
  else
#endif
  pagesPlain(mxGetPr(prhs[0]),mxGetPr(prhs[2]),ia,ib,F,fc,M,N,n,w,s,s + M,s + 2*M,s + 3*M,s + 4*M,s + 5*M,out);
  mxFree(ia); mxFree(ib); mxFree(F); mxFree(fc); mxFree(s);
}
