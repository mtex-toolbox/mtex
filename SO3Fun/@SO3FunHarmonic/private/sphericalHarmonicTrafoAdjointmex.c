/*
 * Adjoint of sphericalHarmonicTrafomex.
 *
 * Syntax
 *   fhat = sphericalHarmonicTrafoAdjointmex(N,v,x,y,z)
 *   fhat = sphericalHarmonicTrafoAdjointmex(N,F)
 *
 * Input
 *  N       - bandwidth
 *  v       - real values, a column per function
 *  x, y, z - directions of any length
 *  F       - (n+1) x at least (N+1) x functions, the Fourier coefficients
 *            sum_r v(t,r) e^{-imr} of the orders m = 0,1,.. on the rings t = (0:n)*pi/n
 *
 * Output
 *  fhat - sum over the directions of v conj(Y), a column per function
 *
 * A direction that is not finite is ignored, the zero vector counts as (0,0,1).
 */
#include "legendre.h"

void mexFunction(int nlhs, mxArray *plhs[], int nrhs, const mxArray *prhs[])
{
  if ((nrhs != 2 && nrhs != 5) || nlhs > 1) mexErrMsgIdAndTxt("sphericalHarmonicTrafoAdjointmex:args","Wrong number of arguments.");
  const int nodes = nrhs == 5;
  for (int i = 0; i < nrhs; i++)
    if (!mxIsDouble(prhs[i]) || mxIsSparse(prhs[i]) || (mxIsComplex(prhs[i]) && (nodes || i != 1)))
      mexErrMsgIdAndTxt("sphericalHarmonicTrafoAdjointmex:type","The arguments must be full double arrays, all but F real.");
  const double bw = mxGetScalar(prhs[0]);
  if (!(bw >= 0) || bw != floor(bw)) mexErrMsgIdAndTxt("sphericalHarmonicTrafoAdjointmex:size","The bandwidth must be a natural number.");
  const int N = bw;
  const mwSize *d = mxGetDimensions(prhs[1]);
  const size_t ld = d[0], M = nodes ? mxGetNumberOfElements(prhs[2]) : d[0],
    nf = nodes ? mxGetN(prhs[1]) : (mxGetNumberOfDimensions(prhs[1]) > 2 ? d[2] : 1), n = M-1;
  if (nodes ? (ld != M || mxGetNumberOfElements(prhs[3]) != M || mxGetNumberOfElements(prhs[4]) != M) : d[1] < (size_t)N+1)
    mexErrMsgIdAndTxt("sphericalHarmonicTrafoAdjointmex:size","The sizes of the arguments do not fit.");
  plhs[0] = mxCreateDoubleMatrix((size_t)(N+1)*(N+1),nf,mxCOMPLEX);
  if (M == 0) return;
  mxComplexDouble *fhat = mxGetComplexDoubles(plhs[0]);

  size_t *off = offsets(N);
  const size_t sz = 4*off[N+1];
  double *R = mxMalloc(2*off[N+1]*sizeof(double)), *l = mxMalloc(off[N+1]*sizeof(double));
  const int n0 = threads_for(30.0*off[N+1]);
  #pragma omp parallel for schedule(dynamic,8) num_threads(n0)
  for (int m = 0; m <= N; m++) recursion(N,m,R+2*off[m],2,l+off[m]);
  int nt = threads_for(12.0*off[N+1]*((nodes ? M : n/2)+7));

  if (nodes)
  {
    /* every thread sums into its own coefficients */
    if ((size_t)nt > M/8+1) nt = M/8+1;
    const double *x = mxGetDoubles(prhs[2]), *y = mxGetDoubles(prhs[3]), *z = mxGetDoubles(prhs[4]);
    double *acc = mxMalloc(nt*sz*sizeof(double));
    for (size_t i = 0; i < nf; i++)
    {
      const double *v = mxGetDoubles(prhs[1]) + i*ld;
      #pragma omp parallel num_threads(nt)
      {
        double *mine = acc + omp_get_thread_num()*sz;
        memset(mine,0,sz*sizeof(double));
        #pragma omp for schedule(static)
        for (size_t j = 0; j < M; j += 8*NB)
        {
          double c[8*NB], s[8*NB], er[8*NB], ei[8*NB], w[8*NB];
          const size_t k = M-j < 8*NB ? M-j : 8*NB;
          const int nb = (k+NB-1)/NB;
          for (size_t t = 0; t < (size_t)nb*NB; t++)
          {
            c[t] = s[t] = w[t] = ei[t] = 0; er[t] = 1;
            if (t >= k) continue;
            const size_t p = j+t;
            const double r = sqrt(x[p]*x[p]+y[p]*y[p]), a = sqrt(r*r+z[p]*z[p]);
            if (!isfinite(a)) continue;
            c[t] = a == 0 ? 1 : z[p]/a; s[t] = a == 0 ? 0 : r/a; w[t] = v[p];
            if (r > 0) { er[t] = x[p]/r; ei[t] = y[p]/r; }
          }
          adjoint_nodes(N,off,R,nb,c,s,er,ei,w,mine);
        }
        #pragma omp for schedule(static)
        for (int m = 0; m <= N; m++)
        {
          for (int p = 1; p < omp_get_num_threads(); p++)
            for (size_t k = 4*off[m]; k < 4*off[m+1]; k++) acc[k] += acc[p*sz+k];
          finish(N,m,acc+4*off[m],l+off[m],fhat+i*(N+1)*(N+1));
        }
      }
    }
    mxFree(acc);
  }
  else
  {
    /* the rings t and pi-t folded, all of them at once for every order */
    const size_t nn = (n/2+1+NB-1)/NB*NB;
    double *c = mxCalloc(3*nn,sizeof(double)), *s = c+nn, *s2 = s+nn;
    for (size_t t = 0; t <= n/2; t++) { c[t] = sin(M_PI*(0.5*n-t)/n); s[t] = sin(M_PI*t/n); s2[t] = s[t]*s[t]; }
    double *buf = mxCalloc((size_t)nt*(5*nn+4*(N/2+1)),sizeof(double));
    mxArray *copy = NULL;
    const mxArray *X = prhs[1];
    if (!mxIsComplex(X)) { copy = mxDuplicateArray(X); mxMakeArrayComplex(copy); X = copy; }
    for (size_t i = 0; i < nf; i++)
    {
      const mxComplexDouble *F = mxGetComplexDoubles(X) + i*ld*d[1];
      #pragma omp parallel for schedule(dynamic) num_threads(nt)
      for (int m = 0; m <= N; m++)
      {
        double *q = buf + (size_t)omp_get_thread_num()*(5*nn+4*(N/2+1)), *zr = q+nn, *zi = zr+nn, *yr = zi+nn, *yi = yr+nn, *acc = yi+nn;
        double cm = seed0();
        for (int j = 0; j < m; j++) cm *= seed_factor(j);
        size_t first = 0;
        for (size_t t = 0; t <= n/2; t++)
        {
          const mxComplexDouble g = F[t+ld*m], h = F[n-t+ld*m];
          const int mid = 2*t == n;
          /* s^m by its half a, since s^m alone can underflow */
          double p = s[t], a = 1;
          for (int j = m/2; j; j >>= 1, p *= p) if (j & 1) a *= p;
          q[t] = cm*a*a*(m & 1 ? s[t] : 1);
          zr[t] = mid ? g.real : g.real+h.real; zi[t] = mid ? g.imag : g.imag+h.imag;
          yr[t] = c[t]*(g.real-h.real); yi[t] = c[t]*(g.imag-h.imag);
          if (order_limit(N,s[t]) < m) first = t+1;
        }
        first = first/NB*NB;
        memset(acc,0,4*steps(N,m)*sizeof(double));
        for (size_t t = first; t <= n/2; t += 8*NB)
        {
          const int nb = (nn-t)/NB < 8 ? (nn-t)/NB : 8;
          project(R+2*off[m],steps(N,m),nb,s2+t,q+t,zr+t,zi+t,yr+t,yi+t,acc);
        }
        finish(N,m,acc,l+off[m],fhat+i*(N+1)*(N+1));
      }
    }
    mxFree(buf); mxFree(c);
    if (copy) mxDestroyArray(copy);
  }
  mxFree(l); mxFree(R); mxFree(off);
}
