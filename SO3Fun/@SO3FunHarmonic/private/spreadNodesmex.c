/*
 * Values at rotations or directions spread by a window onto a lattice of angles,
 * the first step of an adjoint nfft, in one pass that stores a few nodes only.
 *
 * Syntax
 *   g = spreadNodesmex(n,C,v,a,b,c,d,r)
 *   g = spreadNodesmex(n,C,v,x,y,z)
 *
 * Input
 *  n - even numbers > 2w of points [n1 n2 n3] on the circles of ga, be, al of rotations or
 *      [n1 n2] of rho, theta of directions
 *  C - polynomials of the window, column p = 0..w-1 with the highest power first gives the
 *      window of w points, w even, at the distance (z+1)/2+p-w/2, -1 <= z <= 1
 *  v - real values, a column per function
 *  a, b, c, d - quaternion components
 *  x, y, z - directions of any length
 *  r - multiplicity [right,left] of the symmetries about the Z-axis, factors of ga and al
 *
 * Output
 *  g - n1 x (n2/2+w+1) x n3 x functions, the index s = 0,1,.. belongs to the angle
 *      2pi(s-(n+w)/2)/n in the dimensions 1 and 3 and to 2pi(s-w/2)/n in dimension 2
 *
 * A node that is not finite is ignored, the zero vector counts as (0,0,1).
 */
#include "recursion.h"
#pragma GCC diagnostic ignored "-Wpsabi"

#define NN 64                        /* nodes per block */
#define NS 65536                     /* most nodes sorted at once */
#define WM 12                        /* the longest window */

typedef long long vl __attribute__((vector_size(8*VL),aligned(8)));
typedef struct { int so3, w, D; double n[3], r[2]; size_t p1, p2, p3; const double *C, *Q[4]; } lattice;

INLINE vd choose(vl m, vd a, vd b) { return (vd)(((vl)a & m) | ((vl)b & ~m)); }
INLINE vd nearest(vd x) { return (x+6755399441055744.0)-6755399441055744.0; }

/* atan2(y,x)/2pi, the series of atan on |t| <= tan(pi/8) */
INLINE vd turn(vd y, vd x)
{
  const vl sign = (vl)(-0.0-(vd){0});
  const vd ay = (vd)((vl)y & ~sign), ax = (vd)((vl)x & ~sign);
  const vl steep = (vl)(ay > ax);
  const vd mx = choose(steep,ay,ax), mn = choose(steep,ax,ay);
  const vl big = (vl)(mn > 0.41421356237309503*mx);
  vd den = choose(big,mn+mx,mx);
  den = choose((vl)(den == 0),den+1,den);
  const vd t = choose(big,mn-mx,mn)/den, z = t*t;
  vd p = z*(-1./27) + 1./25;
  p = p*z - 1./23; p = p*z + 1./21; p = p*z - 1./19; p = p*z + 1./17; p = p*z - 1./15; p = p*z + 1./13;
  p = p*z - 1./11; p = p*z + 1./9; p = p*z - 1./7; p = p*z + 1./5; p = p*z - 1./3; p = p*z + 1;
  p = p*t*0.15915494309189533577;
  p = choose(big,p+0.125,p); p = choose(steep,0.25-p,p); p = choose((vl)(x < 0),0.5-p,p);
  return (vd)((vl)p | ((vl)y & sign));
}

/* first points s of the windows about the positions t and the values W of their w points */
INLINE void windows(const lattice *G, const double *t, double shift, double *s, double (*W)[NN])
{
  for (int i = 0; i < NN; i += VL)
  {
    const vd x = LD(t+i)-0.5*G->w, f = nearest(x+0.5), z = 2*(f-x)-1;
    ST(s+i,f+shift);
    for (int p = 0; p < G->w; p++)
    {
      const double *c = G->C+G->D*p;
      vd y = z*c[0]+c[1];
      for (int k = 2; k < G->D; k++) y = y*z+c[k];
      ST(W[p]+i,y);
    }
  }
}

typedef struct { double t[3], v; } node;    /* position on the lattice and value */

/* the nodes j.. of a block with the values v */
INLINE void locate_body(const lattice *G, size_t j, int m, const double *v, node *x)
{
  double q[4][NN] = {{0}}, u[NN], c[NN] = {0}, d[NN] = {0}, t[3][NN] = {{0}};
  const int nq = G->so3 ? 4 : 3;
  for (int i = 0; i < m; i++)
  {
    double a = 0;
    for (int k = 0; k < nq; k++) { q[k][i] = G->Q[k][j+i]; a += q[k][i]*q[k][i]; }
    u[i] = v[j+i];
    if (!isfinite(a) || (G->so3 && a == 0)) u[i] = q[0][i] = q[1][i] = q[2][i] = q[3][i] = 0;
    c[i] = sqrt(q[0][i]*q[0][i]+q[3][i]*q[3][i]);
    d[i] = G->so3 ? sqrt(q[1][i]*q[1][i]+q[2][i]*q[2][i]) : sqrt(q[0][i]*q[0][i]+q[1][i]*q[1][i]);
  }
  for (int i = 0; i < NN; i += VL)
  {
    vd x;
    if (G->so3)
    {
      const vd a = turn(LD(q[3]+i),LD(q[0]+i)), b = turn(LD(q[1]+i),LD(q[2]+i)), y = (a-b)*G->r[1];
      x = (a+b)*G->r[0];
      ST(t[1]+i,turn(LD(d+i),LD(c+i))*(2*G->n[1]));
      ST(t[2]+i,(y-nearest(y))*G->n[2]);
    }
    else
    {
      x = turn(LD(q[1]+i),LD(q[0]+i));
      ST(t[1]+i,turn(LD(d+i),LD(q[2]+i))*G->n[1]);
    }
    ST(t[0]+i,(x-nearest(x))*G->n[0]);
  }
  for (int i = 0; i < m; i++) x[i] = (node){{t[0][i],t[1][i],t[2][i]},u[i]};
}

KERNEL(locate,(const lattice *G, size_t j, int m, const double *v, node *x),(G,j,m,v,x))

/* sort M nodes by tiles of the lattice, about as large as a cache, n counts the tiles */
static void sort_nodes(const lattice *G, const node *x, int M, node *y, unsigned *key, unsigned *n)
{
  const int a = G->so3 ? 2 : 0, sa = G->so3 ? 3 : 6, na = ((int)G->n[a]>>sa)+1, nk = na*(((int)G->n[1]>>4)+1);
  memset(n,0,(nk+1)*sizeof(unsigned));
  for (int i = 0; i < M; i++)
  {
    key[i] = ((int)(x[i].t[a]+0.5*G->n[a])>>sa) + na*((int)x[i].t[1]>>3);
    n[key[i]+1]++;
  }
  for (int k = 0; k < nk; k++) n[k+1] += n[k];
  for (int i = 0; i < M; i++) y[n[key[i]]++] = x[i];
}

INLINE void add_windows(const lattice *G, int w, const node *x, int m, double s[3][NN], double W[3][WM][NN], double *g)
{
  const int w3 = G->so3 ? w : 1;
  for (int i = 0; i < m; i++)
  {
    double L[WM] = {0};
    for (int p = 0; p < w; p++) L[p] = x[i].v*W[0][p][i];
    double *o = g+(size_t)s[0][i]+G->p1*((size_t)s[1][i]+G->p2*(size_t)s[2][i]);
    for (int e = 0; e < w3; e++, o += G->p1*(G->p2-w)) for (int f = 0; f < w; f++, o += G->p1)
    {
      const double y = G->so3 ? W[2][e][i]*W[1][f][i] : W[1][f][i];
      for (int p = 0; p < w; p += VL) ST(o+p,LD(o+p)+y*LD(L+p));
    }
  }
}

/* add a block of nodes to the lattice g */
INLINE void spread_body(const lattice *G, const node *x, int m, double *g)
{
  double t[3][NN] = {{0}}, s[3][NN] = {{0}}, W[3][WM][NN];
  for (int i = 0; i < m; i++) for (int k = 0; k < 3; k++) t[k][i] = x[i].t[k];
  windows(G,t[0],0.5*(G->n[0]+G->w),s[0],W[0]);
  windows(G,t[1],0.5*G->w,s[1],W[1]);
  if (G->so3) windows(G,t[2],0.5*(G->n[2]+G->w),s[2],W[2]);
  if (G->w == 6) add_windows(G,6,x,m,s,W,g);
  else if (G->w == 8) add_windows(G,8,x,m,s,W,g);
  else add_windows(G,G->w,x,m,s,W,g);
}

KERNEL(spread,(const lattice *G, const node *x, int m, double *g),(G,x,m,g))

void mexFunction(int nlhs, mxArray *plhs[], int nrhs, const mxArray *prhs[])
{
  if ((nrhs != 6 && nrhs != 8) || nlhs > 1) mexErrMsgIdAndTxt("spreadNodesmex:args","Wrong number of arguments.");
  for (int i = 0; i < nrhs; i++)
    if (!mxIsDouble(prhs[i]) || mxIsSparse(prhs[i]) || mxIsComplex(prhs[i]))
      mexErrMsgIdAndTxt("spreadNodesmex:type","The arguments must be full real double arrays.");
  lattice G = {.so3 = nrhs == 8, .w = mxGetN(prhs[1]), .D = mxGetM(prhs[1]), .n = {1,1,1}, .C = mxGetDoubles(prhs[1])};
  const int dim = 2+G.so3;
  const size_t M = mxGetM(prhs[2]), nf = mxGetN(prhs[2]);
  int ok = mxGetNumberOfElements(prhs[0]) == (size_t)dim && G.w > 0 && G.w <= WM && G.w%2 == 0 && G.D > 1;
  for (int k = 0; k < dim+1; k++) { ok &= mxGetNumberOfElements(prhs[3+k]) == M; G.Q[k] = mxGetDoubles(prhs[3+k]); }
  if (G.so3) ok &= mxGetNumberOfElements(prhs[7]) == 2;
  for (int k = 0; ok && k < dim; k++) { G.n[k] = mxGetDoubles(prhs[0])[k]; ok = G.n[k] > 2*G.w && G.n[k] < 1e5 && G.n[k] == 2*floor(G.n[k]/2); }
  if (!ok) mexErrMsgIdAndTxt("spreadNodesmex:size","The sizes of the arguments do not fit.");
  if (G.so3) memcpy(G.r,mxGetDoubles(prhs[7]),2*sizeof(double));

  /* the lattice of a thread continues behind the period by the length of the window */
  const size_t n1 = G.n[0], n3 = G.n[2];
  G.p1 = n1+G.w+4; G.p2 = (size_t)G.n[1]/2+G.w+1; G.p3 = G.so3 ? n3+G.w+1 : 1;
  const size_t S = G.p1*G.p2*G.p3, tiles = (n1/64+2)*(n3/8+2)*((size_t)G.n[1]/16+2);
  const mwSize d[4] = {n1,G.p2,n3,nf};
  plhs[0] = mxCreateNumericArray(4,d,mxDOUBLE_CLASS,mxREAL);
  double *g = mxGetDoubles(plhs[0]);
  const double *v = mxGetDoubles(prhs[2]);

  /* no more threads than pay for adding up their lattices, which take 2 GB or the memory of the nodes */
  const double work = (double)M*G.w*G.w*(G.so3 ? G.w : 1), mem = fmax(4.0*M,268435456)/S;
  int nt = threads_for(4*work);
  nt = (int)fmax(1,fmin(nt,fmin(mem,1+work/(4.0*S))));
  /* pieces of the nodes, not too few for the lattice as sorting them would be in vain */
  const int ns = (int)fmin(NS,fmax(M/(4.0*nt),S/25.0)+NN)/NN*NN;
  nt = (int)fmin(nt,M/ns+1);
  double **T = mxCalloc(nt,sizeof(double*));
  int failed = 0;
  #pragma omp parallel num_threads(nt)
  {
    const int id = omp_get_thread_num(), used = omp_get_num_threads();
    double *h = T[id] = malloc(S*sizeof(double));
    node *x = malloc(2*(size_t)ns*sizeof(node));
    unsigned *key = malloc((ns+tiles)*sizeof(unsigned));
    #pragma omp atomic
    failed |= !h || !x || !key;
    #pragma omp barrier
    for (size_t f = 0; f < nf && !failed; f++)
    {
      memset(h,0,S*sizeof(double));
      #pragma omp for schedule(dynamic)
      for (long long j = 0; j < (long long)M; j += ns)
      {
        const int m = M-j < (size_t)ns ? (int)(M-j) : ns;
        for (int i = 0; i < m; i += NN) locate(&G,j+i,m-i < NN ? m-i : NN,v+f*M,x+i);
        sort_nodes(&G,x,m,x+ns,key,key+ns);
        for (int i = 0; i < m; i += NN) spread(&G,x+ns+i,m-i < NN ? m-i : NN,h);
      }
      #pragma omp for schedule(static) collapse(2)
      for (long long c = 0; c < (long long)n3; c++) for (long long b = 0; b < (long long)G.p2; b++)
        for (int t = 0; t < used; t++) for (size_t e = c; e < G.p3; e += n3)
        {
          const double *s = T[t]+G.p1*(b+G.p2*e);
          double *o = g+n1*(b+G.p2*(c+n3*f));
          for (size_t a = 0; a < n1; a++) o[a] += s[a];
          for (size_t a = n1; a < G.p1; a++) o[a%n1] += s[a];
        }
    }
    free(h); free(x); free(key);
  }
  if (failed) mexErrMsgIdAndTxt("spreadNodesmex:memory","Out of memory.");
}
