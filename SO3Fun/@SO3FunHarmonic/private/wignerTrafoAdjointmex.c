/*
 * Adjoint of wignerTrafomex.
 *
 * Syntax
 *   fhat = wignerTrafoAdjointmex(N,v,r,a,b,c,d)
 *   fhat = wignerTrafoAdjointmex(N,F,r)
 *   fhat = wignerTrafoAdjointmex(N,G,r,[])
 *
 * Input
 *  N - bandwidth
 *  v - real values, a column per function
 *  r - multiplicity [right,left] of the symmetries about the Z-axis: only the orders
 *      k in r(1)*Z of the first and l in r(2)*Z of the second index are computed
 *  a, b, c, d - quaternion components
 *  F - at least (floor(N/r(1))+1) x (n+1) x H x functions, on the rings be = (0:n)*pi/n
 *      the Fourier coefficients sum v e^{-i(k ga + l al)} of real values, k = r(1)*(k'-1),
 *      l = r(2)*l' at mod(l',H)+1
 *  G - at least floor(N/r(1))+1 x (2N+2) x (2 floor(N/r(2))+2) x functions, the Fourier
 *      coefficients sum v e^{i(k ga + j be + l al)} of j = -N-1:N and l' = -H/2:H/2-1
 *
 * Output
 *  fhat - sum over the rotations of v conj(D), L2 normalised, a column per function
 *
 * A rotation that is not finite is ignored.
 */
#include "wignerd.h"

/* the coefficients of a pair and of its negative orders from the sums acc */
static void finish(int N, pair p, const double *acc, const double *l, mxComplexDouble *f)
{
  for (int o = 0; o < 2; o++)
  {
    if (!p.on[o]) continue;
    const int k = o ? p.b : p.a, m = o ? p.a : p.b;
    const double w = sg(k,m);
    for (int n = p.a; n <= N; n++)
    {
      const double re = w*l[n-p.a]*acc[4*(n-p.a)+2*o], im = w*l[n-p.a]*acc[4*(n-p.a)+2*o+1];
      mxComplexDouble *u = f+entry(n,k,m), *v = f+entry(n,-k,-m);
      v->real = re; v->imag = -im; u->real = re; u->imag = p.a ? im : 0;
    }
  }
}

#define LB (8*NB)                    /* rotations per block */

/* the tables of the rotations j.. of a block and their values, v + LB*nf holds the tables */
static void load_block(int N, size_t M, size_t nf, size_t j, const double *const Q[4], const double *val, double *v)
{
  const size_t k = M-j < LB ? M-j : LB;
  const tables t = split_tables(N,LB,v+LB*nf);
  double q[4][LB];
  memset(v,0,LB*nf*sizeof(double));
  for (size_t i = 0; i < LB; i++)
  {
    double u = 0;
    for (int c = 0; c < 4; c++) { q[c][i] = i < k ? Q[c][j+i] : 0; u += q[c][i]*q[c][i]; }
    if (!isfinite(u) || u == 0) { q[0][i] = 1; q[1][i] = q[2][i] = q[3][i] = 0; }
    else for (size_t c = 0; c < nf; c++) v[c*LB+i] = val[c*M+j+i];
  }
  node_tables(N,LB,LB,q[0],q[1],q[2],q[3],t.y,t.s,t.pc,t.ps,t.eg,t.ea,t.cg,t.ca);
}

/* the contribution of a block to the sums of a pair, acc has 4*ns doubles per function */
static void add_block(int N, pair p, const double *R, double c0, double mg, const double *v, size_t nf, size_t ns, double *acc)
{
  const tables t = split_tables(N,LB,(double*)v+LB*nf);
  const int B = abs(p.b);
  const double sb = p.b < 0 ? -1 : 1, *ga = t.eg+2*p.a*LB, *ab = t.ea+2*B*LB, *gb = t.eg+2*B*LB, *aa = t.ea+2*p.a*LB,
    *cp = t.pc+(p.a+p.b)*LB, *sp = t.ps+(p.a-p.b)*LB;
  double q[LB], ph[4][LB], z[4][LB];
  int skip = 1;
  for (int j = 0; j < LB; j++) skip &= negligible(N,mg,p,t.y[j],t.s[j]);
  if (skip) return;
  for (int j = 0; j < LB; j++)
  {
    q[j] = c0*cp[j]*sp[j];
    ph[0][j] = ga[j]*ab[j] - sb*ga[LB+j]*ab[LB+j]; ph[1][j] = -sb*ga[j]*ab[LB+j] - ga[LB+j]*ab[j];
    ph[2][j] = gb[j]*aa[j] - sb*gb[LB+j]*aa[LB+j]; ph[3][j] = -gb[j]*aa[LB+j] - sb*gb[LB+j]*aa[j];
  }
  for (size_t c = 0; c < nf; c++)
  {
    for (int h = 0; h < 4; h++) for (int j = 0; j < LB; j++) z[h][j] = v[c*LB+j]*ph[h][j];
    project(R+2*p.off,N-p.a+1,8,t.y,q,z[0],z[1],z[2],z[3],acc+4*(c*ns+p.off));
  }
}

void mexFunction(int nlhs, mxArray *plhs[], int nrhs, const mxArray *prhs[])
{
  if ((nrhs != 3 && nrhs != 4 && nrhs != 7) || nlhs > 1) mexErrMsgIdAndTxt("wignerTrafoAdjointmex:args","Wrong number of arguments.");
  const int nodes = nrhs == 7, lattice = nrhs == 4;
  for (int i = 0; i < nrhs; i++)
    if (!mxIsDouble(prhs[i]) || mxIsSparse(prhs[i]) || (mxIsComplex(prhs[i]) && (nodes || i != 1)))
      mexErrMsgIdAndTxt("wignerTrafoAdjointmex:type","The arguments must be full double arrays, all but F real.");
  const double bw = mxGetScalar(prhs[0]);
  if (!(bw >= 0) || bw != floor(bw) || bw > 1000 || mxGetNumberOfElements(prhs[2]) != 2)
    mexErrMsgIdAndTxt("wignerTrafoAdjointmex:size","The bandwidth must be a natural number up to 1000 and r have two elements.");
  const int N = bw, rk = mxGetDoubles(prhs[2])[0], rl = mxGetDoubles(prhs[2])[1];
  const mwSize nd = mxGetNumberOfDimensions(prhs[1]), *d = mxGetDimensions(prhs[1]);
  const size_t M = nodes ? mxGetNumberOfElements(prhs[3]) : 0, K = d[0], n = lattice ? (size_t)N+1 : d[1]-1, H = nd > 2 ? d[2] : 1,
    nf = nodes ? mxGetN(prhs[1]) : (nd > 3 ? d[3] : 1);
  const double *Q[4] = {NULL,NULL,NULL,NULL};
  for (int i = 0; nodes && i < 4; i++)
  {
    if (mxGetNumberOfElements(prhs[3+i]) != M || mxGetM(prhs[1]) != M)
      mexErrMsgIdAndTxt("wignerTrafoAdjointmex:size","v, a, b, c and d must be of equal size.");
    Q[i] = mxGetDoubles(prhs[3+i]);
  }
  if (!nodes && (H <= 2*((size_t)N/rl) || K <= (size_t)N/rk || (lattice && (d[1] != 2*(size_t)N+2 || H != 2*((size_t)N/rl)+2))))
    mexErrMsgIdAndTxt("wignerTrafoAdjointmex:size","F holds less than the orders up to the bandwidth.");
  plhs[0] = mxCreateDoubleMatrix(deg2dim(N+1),nf,mxCOMPLEX);
  mxComplexDouble *fhat = mxGetComplexDoubles(plhs[0]);

  size_t np, ns;
  pair *P = pairs(N,rk,rl,&np,&ns);
  double *R = mxMalloc(3*ns*sizeof(double)), *l = R+2*ns, *sd = seeds(N), *w;
  const int nt = threads_for(12.0*ns*nf*((nodes ? M : n)+8)), own = nodes && M >= (size_t)LB*nt;
  double *acc = mxCalloc((own ? nt : 1)*4*ns*nf,sizeof(double));
  #pragma omp parallel for schedule(dynamic,16) num_threads(nt)
  for (size_t i = 0; i < np; i++) recursion(N,P[i],R+2*P[i].off,2,l+P[i].off);
  const double mg = margin(N);

  if (nodes)
  {
    const size_t sz = tables_size(N,LB) + LB*nf, nbl = (M+LB-1)/LB;
    const double *val = mxGetDoubles(prhs[1]);
    if (own)
    {
      /* every thread takes blocks and has its own sums */
      w = mxMalloc(nt*sz*sizeof(double));
      #pragma omp parallel for schedule(static) num_threads(nt)
      for (size_t b = 0; b < nbl; b++)
      {
        const int th = omp_get_thread_num();
        load_block(N,M,nf,b*LB,Q,val,w+th*sz);
        for (size_t i = 0; i < np; i++)
          add_block(N,P[i],R,sd[P[i].a*P[i].a+P[i].a+P[i].b],mg,w+th*sz,nf,ns,acc+th*4*ns*nf);
      }
    }
    else
    {
      /* every thread takes pairs, for all blocks */
      w = mxMalloc(nbl*sz*sizeof(double));
      #pragma omp parallel num_threads(nt)
      {
        #pragma omp for schedule(static)
        for (size_t b = 0; b < nbl; b++) load_block(N,M,nf,b*LB,Q,val,w+b*sz);
        #pragma omp for schedule(dynamic,2)
        for (size_t i = 0; i < np; i++)
          for (size_t b = 0; b < nbl; b++)
            add_block(N,P[i],R,sd[P[i].a*P[i].a+P[i].a+P[i].b],mg,w+b*sz,nf,ns,acc);
      }
    }
  }
  else
  {
    /* all rings at once for every pair */
    const size_t nn = (n+NB)/NB*NB, sz = 9*nn, J = d[1];
    betaFFT W = {0,0,0,{NULL,NULL}};
    if (lattice) W = beta_matrix(N);
    mxArray *copy = NULL;
    const mxArray *X = prhs[1];
    if (!mxIsComplex(X)) { copy = mxDuplicateArray(X); mxMakeArrayComplex(copy); X = copy; }
    w = mxCalloc(nt*sz + (4*(size_t)N+6)*nn,sizeof(double));
    double *y = w+nt*sz, *s = y+nn, *pc = s+nn, *ps = pc+(2*N+2)*nn;
    for (size_t t = 0; t < nn; t++)
    {
      const double h = M_PI*(t <= n ? t : 0)/(2*n), u = sin(M_PI/2-h), v = sin(h);
      y[t] = 2*v*v; s[t] = 2*u*v; pc[t] = ps[t] = 1;
      for (int j = 1; j <= 2*N; j++) { pc[j*nn+t] = pc[(j-1)*nn+t]*u; ps[j*nn+t] = ps[(j-1)*nn+t]*v; }
    }
    #pragma omp parallel for schedule(dynamic,4) num_threads(nt)
    for (size_t i = 0; i < np; i++)
    {
      const pair p = P[i];
      double *q = w + omp_get_thread_num()*sz, *z = q+nn;
      const double c0 = sd[p.a*p.a+p.a+p.b];
      size_t lo = n+1, hi = 0;
      for (size_t t = 0; t <= n; t++)
        if (!negligible(N,mg,p,y[t],s[t])) { if (lo > t) lo = t; hi = t; }
      if (lo > hi) continue;
      lo = lo/NB*NB;
      for (size_t t = lo; t < nn; t++) q[t] = c0*pc[(p.a+p.b)*nn+t]*ps[(p.a-p.b)*nn+t];
      for (size_t c = 0; c < nf; c++)
      {
        const int odd = abs(p.a+p.b) % 2;
        double *x = lattice ? z+4*nn : z;
        for (int o = 0; o < 2; o++)
        {
          const int k = o ? p.b : p.a, m = o ? p.a : p.b, r = k < 0 ? -m/rl : m/rl;
          const double e = k < 0 ? -1 : 1;
          double *re = x+2*o*nn, *im = re+nn;
          memset(re,0,2*nn*sizeof(double));
          if (!p.on[o]) continue;
          const mxComplexDouble *g = mxGetComplexDoubles(X) + K*J*H*c + abs(k)/rk;
          if (lattice) /* the sum or difference of j and -j, times -i for the odd ones */
          {
            const mxComplexDouble *u = g + K*J*(r+H/2) + K*(N+1), *v = u;
            re[0] = odd ? 0 : u->real; im[0] = odd ? 0 : e*u->imag;
            for (int t = 1; t <= N; t++)
            {
              u += K; v -= K;
              re[t] = odd ? u->imag-v->imag : u->real+v->real;
              im[t] = odd ? e*(v->real-u->real) : e*(u->imag+v->imag);
            }
          }
          else
          {
            g += K*J*(((r % (int)H)+H)%H);
            for (size_t t = lo; t <= n; t++) { re[t] = g[K*t].real; im[t] = -e*g[K*t].imag; }
          }
        }
        if (lattice) from_fourier(W.w[odd],W.m,W.h,W.ld,odd,x,nn,z);
        for (size_t t = lo; t <= hi; t += 8*NB)
        {
          const int nb = (hi-t)/NB+1 < 8 ? (int)((hi-t)/NB+1) : 8;
          project(R+2*p.off,N-p.a+1,nb,y+t,q+t,z+t,z+nn+t,z+2*nn+t,z+3*nn+t,acc+4*(c*ns+p.off));
        }
      }
    }
    if (copy) mxDestroyArray(copy);
    if (lattice) mxFree(W.w[0]);
  }

  #pragma omp parallel for schedule(dynamic,16) num_threads(nt)
  for (size_t i = 0; i < np; i++)
    for (size_t c = 0; c < nf; c++)
    {
      double *u = acc+4*(c*ns+P[i].off);
      for (int th = 1; own && th < nt; th++)
        for (int k = 0; k < 4*(N-P[i].a+1); k++) u[k] += u[th*4*ns*nf+k];
      finish(N,P[i],u,l+P[i].off,fhat+c*deg2dim(N+1));
    }
  mxFree(w); mxFree(acc); mxFree(sd); mxFree(R); mxFree(P);
}
