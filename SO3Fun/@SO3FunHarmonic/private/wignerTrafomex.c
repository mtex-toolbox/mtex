/*
 * Values of functions on SO(3) given by their Wigner coefficients.
 *
 * Syntax
 *   f = wignerTrafomex(N,fhat,r,a,b,c,d)   % at rotations
 *   F = wignerTrafomex(N,fhat,r,[n,H])     % on the rings be = (0:n)*pi/n
 *   G = wignerTrafomex(N,fhat,r,[])        % the Fourier coefficients in all angles
 *
 * Input
 *  N    - bandwidth
 *  fhat - L2 normalised Wigner coefficients up to degree N or more, a column per function
 *  r    - multiplicity [right,left] of the symmetries about the Z-axis: only the
 *         orders k in r(1)*Z of the first and l in r(2)*Z of the second index are read
 *  a, b, c, d - quaternion components
 *
 * Output
 *  f - a column per function; if they are not all real valued up to a relative
 *      error of 1e-4 the real parts of all followed by the imaginary parts of all
 *  F - (floor(N/r(1))+1) x (n+1) x H x columns of f, for k = r(1)*(k'-1) >= 0 the
 *      Fourier coefficients of these real functions, those of the order
 *      l = r(2)*l' at mod(l',H)+1, H > 2 floor(N/r(2)):
 *      f = Re sum_k w_k sum_l F e^{i(k ga + l al)}, w_0 = 1, all other w_k = 2
 *  G - the conjugates for the frequencies j = -N-1:N in be, l' = -H/2:H/2-1 with
 *      H = 2 floor(N/r(2))+2, and k = 0 halved: f = 2 Re sum G e^{-i(k ga + j be + l al)},
 *      zero padded to an even number of orders k
 *
 * A rotation that is not finite gives NaN.
 */
#include "wignerd.h"

/* the table of the real part (part 0) or imaginary part (part 1) of a function;
 * *defect is how far it is from real valued, sum |f(n,k,l) - conj f(n,-k,-l)|^2, and
 * *norm the sum of all |f|^2 */
static void synthesis_table(int N, const pair *P, size_t np, const mxComplexDouble *f, int part, int nt, double *T, double *defect, double *norm)
{
  double dd = 0, nn = 0;
  #pragma omp parallel for schedule(dynamic,16) num_threads(nt) reduction(+:dd,nn)
  for (size_t i = 0; i < np; i++)
  {
    const pair p = P[i];
    double l[2048], *t = T+6*p.off;
    recursion(N,p,t,6,l);
    for (int o = 0; o < 2; o++)
    {
      const int k = o ? p.b : p.a, m = o ? p.a : p.b;
      const double w = sg(k,m)*(p.a ? 2 : 1);
      for (int n = p.a; n <= N; n++)
      {
        double *c = t+6*(n-p.a)+2+2*o;
        c[0] = c[1] = 0;
        if (!p.on[o]) continue;
        const mxComplexDouble u = f[entry(n,k,m)], v = f[entry(n,-k,-m)];
        const double re = u.real-v.real, im = u.imag+v.imag, e = w*l[n-p.a]/2;
        dd += re*re + im*im;
        nn += u.real*u.real + u.imag*u.imag + v.real*v.real + v.imag*v.imag;
        if (part == 0) { c[0] = e*(u.real+v.real); c[1] = e*(u.imag-v.imag); }
        else           { c[0] = e*im;              c[1] = -e*re; }
      }
    }
  }
  *defect = dd; *norm = nn;
}

void mexFunction(int nlhs, mxArray *plhs[], int nrhs, const mxArray *prhs[])
{
  if ((nrhs != 4 && nrhs != 7) || nlhs > 1) mexErrMsgIdAndTxt("wignerTrafomex:args","Wrong number of arguments.");
  for (int i = 0; i < nrhs; i++)
    if (!mxIsDouble(prhs[i]) || mxIsSparse(prhs[i]) || (i != 1 && mxIsComplex(prhs[i])))
      mexErrMsgIdAndTxt("wignerTrafomex:type","The arguments must be full double arrays.");
  const double bw = mxGetScalar(prhs[0]);
  const size_t ld = mxGetM(prhs[1]), nf = mxGetN(prhs[1]);
  if (!(bw >= 0) || bw != floor(bw) || bw > 1000 || ld < deg2dim(bw+1))
    mexErrMsgIdAndTxt("wignerTrafomex:size","fhat holds less than the coefficients up to the bandwidth, or the bandwidth is above 1000.");
  const int N = bw, nodes = nrhs == 7, lattice = !nodes && mxIsEmpty(prhs[3]);
  if (mxGetNumberOfElements(prhs[2]) != 2 || (!nodes && !lattice && mxGetNumberOfElements(prhs[3]) != 2))
    mexErrMsgIdAndTxt("wignerTrafomex:size","r and [n,H] have two elements.");
  const int rk = mxGetDoubles(prhs[2])[0], rl = mxGetDoubles(prhs[2])[1];

  mxArray *copy = NULL;
  const mxArray *X = prhs[1];
  if (!mxIsComplex(X)) { copy = mxDuplicateArray(X); mxMakeArrayComplex(copy); X = copy; }
  const mxComplexDouble *fhat = mxGetComplexDoubles(X);

  size_t np, ns;
  pair *P = pairs(N,rk,rl,&np,&ns);
  double *T = mxMalloc(6*ns*sizeof(double)*nf), *sd = seeds(N);
  const int n0 = threads_for(60.0*ns);
  int real = 1;
  for (size_t i = 0; i < nf; i++)
  {
    double d, a;
    synthesis_table(N,P,np,fhat+i*ld,0,n0,T+6*ns*i,&d,&a);
    if (d > 1e-8*a) real = 0;
  }
  const size_t nr = real ? nf : 2*nf;

  size_t M = 0, n = 0, H = 0, K = N/rk+1;
  const double *Q[4] = {NULL,NULL,NULL,NULL};
  double *f = NULL;
  mxComplexDouble *F = NULL;
  if (nodes)
  {
    M = mxGetNumberOfElements(prhs[3]);
    for (int i = 0; i < 4; i++)
    {
      if (mxGetNumberOfElements(prhs[3+i]) != M) mexErrMsgIdAndTxt("wignerTrafomex:size","a, b, c and d must be of equal size.");
      Q[i] = mxGetDoubles(prhs[3+i]);
    }
    plhs[0] = mxCreateDoubleMatrix(M,nr,mxREAL);
    f = mxGetDoubles(plhs[0]);
  }
  else
  {
    n = lattice ? N+1.0 : mxGetDoubles(prhs[3])[0]; H = lattice ? 2.0*(N/rl)+2 : mxGetDoubles(prhs[3])[1];
    if (lattice) K += K % 2;
    if (H <= 2*((size_t)N/rl)) mexErrMsgIdAndTxt("wignerTrafomex:size","H is too small for the orders of the function.");
    const mwSize dims[4] = {K,lattice ? 2*n : n+1,H,nr};
    plhs[0] = mxCreateNumericArray(4,dims,mxDOUBLE_CLASS,mxCOMPLEX);
    F = mxGetComplexDoubles(plhs[0]);
  }

  const int nt = threads_for(12.0*ns*((nodes ? M : n)+8));
  double *w;
  if (nodes)
  {
    const size_t sz = tables_size(N,8*NB) + 8*NB;
    size_t chunk = M/(4*nt) + 1;
    chunk = chunk > 8*NB ? 8*NB : (chunk+NB-1)/NB*NB;
    w = mxMalloc(nt*sz*sizeof(double));
    for (size_t i = 0; i < nr; i++)
    {
      if (i >= nf) { double d, a; synthesis_table(N,P,np,fhat+(i-nf)*ld,1,n0,T+6*ns*(i-nf),&d,&a); }
      const double *Ti = T+6*ns*(i%nf);
      #pragma omp parallel for schedule(dynamic) num_threads(nt)
      for (size_t j = 0; j < M; j += chunk)
      {
        double *v = w + omp_get_thread_num()*sz;
        const tables t = split_tables(N,8*NB,v+8*NB);
        const size_t k = M-j < chunk ? M-j : chunk;
        node_tables(N,k,8*NB,Q[0]+j,Q[1]+j,Q[2]+j,Q[3]+j,t.y,t.s,t.pc,t.ps,t.eg,t.ea,t.cg,t.ca);
        eval_nodes(N,P,np,Ti,sd,(k+NB-1)/NB,t.y,t.s,t.pc,t.ps,t.eg,t.ea,v);
        memcpy(f+i*M+j,v,k*sizeof(double));
      }
    }
  }
  else
  {
    /* all rings at once for every pair */
    const size_t nn = (n+NB)/NB*NB, sz = 9*nn, J = lattice ? 2*n : n+1;
    betaFFT W = {0,0,0,{NULL,NULL}};
    if (lattice) W = beta_matrix(N);
    const double mg = margin(N);
    w = mxCalloc(nt*sz + (4*(size_t)N+6)*nn,sizeof(double));
    double *y = w+nt*sz, *s = y+nn, *pc = s+nn, *ps = pc+(2*N+2)*nn;
    for (size_t t = 0; t < nn; t++)
    {
      const double h = M_PI*(t <= n ? t : 0)/(2*n), u = sin(M_PI/2-h), v = sin(h);
      y[t] = 2*v*v; s[t] = 2*u*v; pc[t] = ps[t] = 1;
      for (int j = 1; j <= 2*N; j++) { pc[j*nn+t] = pc[(j-1)*nn+t]*u; ps[j*nn+t] = ps[(j-1)*nn+t]*v; }
    }
    for (size_t i = 0; i < nr; i++)
    {
      if (i >= nf) { double d, a; synthesis_table(N,P,np,fhat+(i-nf)*ld,1,n0,T+6*ns*(i-nf),&d,&a); }
      const double *Ti = T+6*ns*(i%nf);
      mxComplexDouble *Fi = F+i*K*J*H;
      #pragma omp parallel for schedule(dynamic,4) num_threads(nt)
      for (size_t j = 0; j < np; j++)
      {
        const pair p = P[j];
        const int a = p.a;
        double *q = w + omp_get_thread_num()*sz, *g = q+nn;
        const double c0 = sd[a*a+a+p.b];
        size_t lo = n+1, hi = 0;
        for (size_t t = 0; t <= n; t++)
          if (!negligible(N,mg,p,y[t],s[t])) { if (lo > t) lo = t; hi = t; }
        if (lo > hi) continue;
        lo = lo/NB*NB;
        for (size_t t = lo; t < nn; t++) q[t] = c0*pc[(a+p.b)*nn+t]*ps[(a-p.b)*nn+t];
        eval_pair(Ti+6*p.off,N-a+1,(hi-lo)/NB+1,y+lo,q+lo,nn,g+lo);
        const int odd = abs(a+p.b) % 2;
        if (lattice)
        {
          for (int c = 0; c < 4; c++)
            for (size_t t = 0; t <= n; t++) if (t < lo || t > hi) g[c*nn+t] = 0;
          to_fourier(W.w[odd],W.m,W.h,W.ld,odd,g,nn,g+4*nn);
          g += 4*nn;
        }
        for (int o = 0; o < 2; o++)
        {
          if (!p.on[o]) continue;
          const int k = o ? p.b : a, l = o ? a : p.b;
          const double *re = g+2*o*nn, *im = re+nn, v = a ? 0.5 : 1;
          /* (k,l) and, on k = 0, also (0,-l) */
          for (int c = 0; c < (k == 0 && l ? 2 : 1); c++)
          {
            const double e = (k < 0) != c ? -v : v;
            const int r = (k < 0) != c ? -l/rl : l/rl;
            if (!lattice)
            {
              mxComplexDouble *z = Fi + abs(k)/rk + K*J*(((r % (int)H)+H)%H);
              for (size_t t = lo; t <= hi; t++) { z[K*t].real = v*re[t]; z[K*t].imag = -e*im[t]; }
              continue;
            }
            const double u = k ? v : v/2, x = k ? e : e/2;
            mxComplexDouble *z = Fi + abs(k)/rk + K*J*(r+H/2) + K*(N+1), *y = z;
            if (odd) /* i times the sums, minus that at -j */
              for (int t = 0; t <= N; t++, z += K, y -= K)
              {
                z->real = -x*im[t]; z->imag = u*re[t]; y->real = -z->real; y->imag = -z->imag;
              }
            else
              for (int t = 0; t <= N; t++, z += K, y -= K) { z->real = u*re[t]; z->imag = x*im[t]; *y = *z; }
          }
        }
      }
    }
    if (lattice) mxFree(W.w[0]);
  }
  mxFree(w); mxFree(sd); mxFree(T); mxFree(P);
  if (copy) mxDestroyArray(copy);
}
