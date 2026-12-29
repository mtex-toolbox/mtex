/*
 * Values of spherical functions given by their harmonic coefficients.
 *
 * Syntax
 *   f = sphericalHarmonicTrafomex(N,fhat,x,y,z)   % at directions
 *   F = sphericalHarmonicTrafomex(N,fhat,n)       % on the rings t = (0:n)*pi/n
 *
 * Input
 *  N       - bandwidth
 *  fhat    - harmonic coefficients up to degree N or more, a column per function
 *  x, y, z - directions of any length
 *
 * Output
 *  f - a column per function; if they are not all real valued up to a relative
 *      error of 1e-4 the real parts of all followed by the imaginary parts of all
 *  F - (n+1) x (N+1) x columns of f, the Fourier coefficients of the orders
 *      0..N in the azimuth r of these real functions: f = F_0 + 2 Re sum F_m e^{imr}
 *
 * A direction that is not finite gives NaN, the zero vector counts as (0,0,1).
 */
#include "legendre.h"

/* whether fhat(n,-m) = conj fhat(n,m) up to 1e-4 for every function */
static int is_real(int N, const mxComplexDouble *f, size_t ld, size_t nf)
{
  for (size_t i = 0; i < nf; i++, f += ld)
  {
    double d = 0, a = 0;
    for (size_t n = 0; n <= (size_t)N; n++)
      for (size_t k = n*n, r = k+2*n; k < (n+1)*(n+1); k++, r--)
      {
        const double u = f[k].real-f[r].real, v = f[k].imag+f[r].imag;
        d += u*u + v*v; a += f[k].real*f[k].real + f[k].imag*f[k].imag;
      }
    if (d > 1e-8*a) return 0;
  }
  return 1;
}

void mexFunction(int nlhs, mxArray *plhs[], int nrhs, const mxArray *prhs[])
{
  if ((nrhs != 3 && nrhs != 5) || nlhs > 1) mexErrMsgIdAndTxt("sphericalHarmonicTrafomex:args","Wrong number of arguments.");
  for (int i = 0; i < nrhs; i++)
    if (!mxIsDouble(prhs[i]) || mxIsSparse(prhs[i]) || (i != 1 && mxIsComplex(prhs[i])))
      mexErrMsgIdAndTxt("sphericalHarmonicTrafomex:type","The arguments must be full double arrays.");
  const double bw = mxGetScalar(prhs[0]);
  const size_t ld = mxGetM(prhs[1]), nf = mxGetN(prhs[1]);
  if (!(bw >= 0) || bw != floor(bw) || ld < (bw+1)*(bw+1))
    mexErrMsgIdAndTxt("sphericalHarmonicTrafomex:size","fhat holds less than the coefficients up to the bandwidth.");
  const int N = bw;

  mxArray *copy = NULL;
  const mxArray *X = prhs[1];
  if (!mxIsComplex(X)) { copy = mxDuplicateArray(X); mxMakeArrayComplex(copy); X = copy; }
  const mxComplexDouble *fhat = mxGetComplexDoubles(X);
  const size_t nr = is_real(N,fhat,ld,nf) ? nf : 2*nf;
  size_t *off = offsets(N);
  const int nodes = nrhs == 5;
  const size_t M = mxGetNumberOfElements(prhs[2]);
  const double *x = mxGetDoubles(prhs[2]), *y = NULL, *z = NULL;
  size_t n = 0;
  double *f = NULL;
  mxComplexDouble *F = NULL;
  if (nodes)
  {
    if (mxGetNumberOfElements(prhs[3]) != M || mxGetNumberOfElements(prhs[4]) != M)
      mexErrMsgIdAndTxt("sphericalHarmonicTrafomex:size","x, y and z must be of equal size.");
    y = mxGetDoubles(prhs[3]); z = mxGetDoubles(prhs[4]);
    plhs[0] = mxCreateDoubleMatrix(M,nr,mxREAL);
    f = mxGetDoubles(plhs[0]);
  }
  else
  {
    n = mxGetScalar(prhs[2]);
    const mwSize dims[3] = {n+1,N+1,nr};
    plhs[0] = mxCreateNumericArray(3,dims,mxDOUBLE_CLASS,mxCOMPLEX);
    F = mxGetComplexDoubles(plhs[0]);
  }

  for (size_t i = 0; i < nr; i++)
  {
    double *T = synthesis_table(N,off,fhat+(i%nf)*ld,i >= nf,threads_for(30.0*off[N+1]));
    const int nt = threads_for(12.0*off[N+1]*((nodes ? M : n/2)+7));
    if (nodes)
    {
      double *fi = f + i*M;
      size_t chunk = M/(4*nt) + 1;
      chunk = chunk > 8*NB ? 8*NB : (chunk+NB-1)/NB*NB;
      #pragma omp parallel for schedule(dynamic) num_threads(nt)
      for (size_t j = 0; j < M; j += chunk)
      {
        double c[8*NB], s[8*NB], er[8*NB], ei[8*NB], v[8*NB];
        const size_t k = M-j < chunk ? M-j : chunk;
        const int nb = (k+NB-1)/NB;
        for (size_t t = 0; t < (size_t)nb*NB; t++)
        {
          const size_t p = j + (t < k ? t : 0);
          const double r = sqrt(x[p]*x[p]+y[p]*y[p]), a = sqrt(r*r+z[p]*z[p]);
          c[t] = a == 0 ? 1 : z[p]/a; s[t] = a == 0 ? 0 : r/a;
          er[t] = r > 0 ? x[p]/r : 1; ei[t] = r > 0 ? y[p]/r : 0;
        }
        eval_nodes(N,off,T,nb,c,s,er,ei,v);
        memcpy(fi+j,v,k*sizeof(double));
      }
    }
    else
    {
      mxComplexDouble *Fi = F + i*(N+1)*(n+1);
      #pragma omp parallel for schedule(dynamic) num_threads(nt)
      for (size_t j = 0; j <= n/2; j += NB)
      {
        double c[NB], s[NB];
        mxComplexDouble *g[NB], *h[NB];
        for (size_t t = 0; t < NB; t++)
        {
          const size_t p = j+t <= n/2 ? j+t : j;
          c[t] = sin(M_PI*(0.5*n-p)/n); s[t] = sin(M_PI*p/n);
          g[t] = Fi+p; h[t] = Fi+n-p;
        }
        eval_rings(N,off,T,c,s,n+1,g,h);
      }
    }
    mxFree(T);
  }
  mxFree(off);
  if (copy) mxDestroyArray(copy);
}
