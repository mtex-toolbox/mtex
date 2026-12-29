/*
 * Sums over the degrees n of Wigner-d functions of fixed orders. With
 * p_n(b) = sqrt(2n+1) |d^n_{k,l}(b)|, up to the sign it has at small b, and
 * x = cos b these are
 *   x p_n = B_{n+1} p_{n+1} + e_n p_n + B_n p_{n-1},   e_n = kl/(n(n+1)),
 *   B_n^2 = (n^2-k^2)(n^2-l^2)/(n^2(4n^2-1)),
 * and p_n = l_n q_n with
 *   q_{n+1} = (al_n y + be_n) q_n - q_{n-1},   y = 1-x,
 *   al_n = -l_n^2,  be_n = (1-e_n) l_n^2,  l_{n+1} = 1/(l_n B_{n+1}).
 * The orders (k,l), (l,k) and their negatives have the same p_n, so one
 * recursion for every pair (a,b), a >= |b|, serves all of them. The Wigner-D
 * function of the rotation with nfft Euler angles (al,be,ga) is
 *   sqrt(2n+1) D^n_{k,l} = sg(k,l) p_n(be) e^{-i(k ga + l al)}
 * and a real valued function f(n,-k,-l) = conj f(n,k,l) needs only k = a, l = b
 * and k = b, l = a.
 */
#include "recursion.h"

static size_t deg2dim(size_t n) { return n ? n*(2*n-1)*(2*n+1)/3 : 0; }
static double parity(int k) { return k & 1 ? -1 : 1; }
static double sg(int k, int l) { return (k > 0 ? parity(k) : 1)*(l > 0 ? parity(l) : 1)*(l > k ? parity(l-k) : 1); }

/* a pair of orders with its steps n = a..N, starting at step off of the tables;
 * on[0] whether (k,l) = (a,b) and on[1] whether (b,a) is on the lattice of the
 * symmetries, (a,b) and (b,a) being the same for a = |b| */
typedef struct { int a, b, on[2]; size_t off; } pair;

static pair *pairs(int N, int rk, int rl, size_t *np, size_t *ns)
{
  pair *P = mxMalloc((size_t)(N+1)*(N+1)*sizeof(pair));
  *np = 0; *ns = 0;
  for (int a = 0; a <= N; a++)
    for (int b = -a; b <= a; b++)
    {
      pair p = {a,b,{a % rk == 0 && b % rl == 0, abs(b) < a && b % rk == 0 && a % rl == 0},*ns};
      if (!p.on[0] && !p.on[1]) continue;
      P[(*np)++] = p; *ns += N-a+1;
    }
  return P;
}

/* al, be of a pair to T, T+w, ... and l_n */
static void recursion(int N, pair p, double *T, int w, double *l)
{
  double l2 = 1;
  for (int n = p.a; n <= N; n++, T += w)
  {
    const double m = n+1.0, a2 = (double)p.a*p.a, b2 = (double)p.b*p.b;
    T[0] = -l2; T[1] = l2*(1 - (n ? (double)p.a*p.b/(n*m) : 0));
    l[n-p.a] = sqrt(l2);
    l2 = m*m*(4*m*m-1)/((m*m-a2)*(m*m-b2)*l2);
  }
}

/* p_a of a pair is seed(a,b) cos(be/2)^{a+b} sin(be/2)^{a-b} */
static double *seeds(int N)
{
  double *s = mxMalloc((size_t)(N+1)*(N+1)*sizeof(double));
  for (int a = 0; a <= N; a++)
  {
    double c = sqrt(2.0*a+1);
    for (int i = 0; i <= 2*a; i++) { s[a*a+i] = c; c *= sqrt((2.0*a-i)/(i+1)); }
  }
  return s;
}

/* whether p_n < 1e-18 for all n <= N, s = sin b */
INLINE int negligible(int N, double c, pair p, double y, double s)
{
  const double r = N*s + c;
  return (double)(p.a-p.b)*(p.a-p.b) + 2.0*p.a*p.b*y > r*r;
}
static double margin(int N) { return 8*cbrt(N+1.0) + 6; }

/* the coefficients of a function on SO(3), fhat(n,k,l) of degree n starting at
 * deg2dim(n), k the first index */
static size_t entry(size_t n, int k, int l) { return deg2dim(n) + (n+l)*(2*n+1) + n+k; }

/* values of a real function at nb blocks of nodes: pc, ps the powers of cos(be/2),
 * sin(be/2), eg and ea the phases e^{-ik ga}, e^{-ik al} for k = 0..N, 8*NB per power */
INLINE void eval_nodes_body(int N, const pair *P, size_t np, const double *T, const double *sd, int nb, const double *y,
  const double *s, const double *pc, const double *ps, const double *eg, const double *ea, double *f)
{
  const double mg = margin(N);
  memset(f,0,nb*NB*sizeof(double));
  for (size_t i = 0; i < np; i++)
  {
    const pair p = P[i];
    const int B = abs(p.b);
    const double sb = p.b < 0 ? -1 : 1, c0 = sd[p.a*p.a+p.a+p.b];
    const double *cp = pc+(p.a+p.b)*8*NB, *sp = ps+(p.a-p.b)*8*NB,
      *ga = eg+2*p.a*8*NB, *ab = ea+2*B*8*NB, *gb = eg+2*B*8*NB, *aa = ea+2*p.a*8*NB;
    for (int t = 0; t < nb*NB; t += NB)
    {
      int skip = 1;
      for (int j = 0; j < NB; j++) skip &= negligible(N,mg,p,y[t+j],s[t+j]);
      if (skip) continue;
      double q[NB];
      vd E[4], O[4];
      ST(q,c0*LD(cp+t)*LD(sp+t)); ST(q+4,c0*LD(cp+t+4)*LD(sp+t+4));
      sums(T+6*p.off,N-p.a+1,y+t,q,E,O);
      for (int h = 0; h < 2; h++)
      {
        const int u = t+4*h, v = u+8*NB;
        const vd c1 = LD(ga+u), s1 = LD(ga+v), c2 = LD(ab+u), s2 = sb*LD(ab+v);
        const vd c3 = LD(gb+u), s3 = sb*LD(gb+v), c4 = LD(aa+u), s4 = LD(aa+v);
        ST(f+u, LD(f+u) + E[h]*(c1*c2-s1*s2) - E[2+h]*(c1*s2+s1*c2) + O[h]*(c3*c4-s3*s4) - O[2+h]*(c3*s4+s3*c4));
      }
    }
  }
}
KERNEL(eval_nodes,(int N, const pair *P, size_t np, const double *T, const double *sd, int nb, const double *y, const double *s, const double *pc, const double *ps, const double *eg, const double *ea, double *f),(N,P,np,T,sd,nb,y,s,pc,ps,eg,ea,f))

/* E, O of one pair at nb blocks of nodes as 4 arrays of w nodes */
INLINE void eval_pair_body(const double *T, int K, int nb, const double *y, const double *q, size_t w, double *out)
{
  for (int t = 0; t < nb*NB; t += NB)
  {
    vd E[4], O[4];
    sums(T,K,y+t,q+t,E,O);
    for (int h = 0; h < 2; h++)
    {
      ST(out+t+4*h,E[h]); ST(out+w+t+4*h,E[2+h]); ST(out+2*w+t+4*h,O[h]); ST(out+3*w+t+4*h,O[2+h]);
    }
  }
}
KERNEL(eval_pair,(const double *T, int K, int nb, const double *y, const double *q, size_t w, double *out),(T,K,nb,y,q,w,out))

/* The Fourier coefficients in beta: a sum F over p_n with k+l even is even in beta and
 * one with k+l odd is odd, so with its values on the rings i*pi/m, m = N+1,
 *   F(be) = sum_j d_j e^{-ij be},  d_j = sum_i W(j,i) F_i,      d_{-j} = d_j   (even)
 *                                  d_j = i sum_i W(j,i) F_i,    d_{-j} = -d_j  (odd)
 * for j = 0..N. W is the cosine or sine matrix; W(j,m-i) = +-W(j,i) leaves half of it,
 * h = m/2+1 entries per row, ld = a multiple of NB apart */
typedef struct { int m, h, ld; double *w[2]; } betaFFT;
static betaFFT beta_matrix(int N)
{
  const int m = N+1, h = m/2+1, ld = (h+NB-1)/NB*NB;
  betaFFT B = {m,h,ld,{NULL,NULL}};
  B.w[0] = mxCalloc(2*(size_t)ld*m,sizeof(double)); B.w[1] = B.w[0]+(size_t)ld*m;
  for (int j = 0; j < m; j++)
    for (int i = 0; i < h; i++)
    {
      const double v = (i == 0 || 2*i == m ? 0.5 : 1)/m, x = M_PI*(((size_t)i*j) % (2*m))/m;
      B.w[0][j*(size_t)ld+i] = v*cos(x);
      B.w[1][j*(size_t)ld+i] = v*sin(x);
    }
  return B;
}

/* d = W F for 4 functions, the values x at m+1 rings and the result d w apart; the
 * entries i and m-i of F are summed or subtracted, as j and the parity want it */
INLINE void to_fourier_body(const double *W, int m, int h, int ld, int odd, const double *x, size_t w, double *d)
{
  double p[2][4][520];
  for (int c = 0; c < 4; c++)
    for (int i = 0; i < ld; i++)
    {
      const double u = i < h ? x[c*w+i] : 0, v = i < h ? x[c*w+m-i] : 0;
      p[0][c][i] = u+v; p[1][c][i] = u-v;
    }
  for (int j = 0; j < m; j++, W += ld)
  {
    double (*y)[520] = p[(j+odd) & 1];
    vd a = {0}, b = {0}, e = {0}, f = {0};
    for (int i = 0; i < ld; i += 4)
    {
      const vd t = LD(W+i);
      a += t*LD(y[0]+i); b += t*LD(y[1]+i); e += t*LD(y[2]+i); f += t*LD(y[3]+i);
    }
    d[j] = a[0]+a[1]+a[2]+a[3]; d[w+j] = b[0]+b[1]+b[2]+b[3];
    d[2*w+j] = e[0]+e[1]+e[2]+e[3]; d[3*w+j] = f[0]+f[1]+f[2]+f[3];
  }
}
KERNEL(to_fourier,(const double *W, int m, int h, int ld, int odd, const double *x, size_t w, double *d),(W,m,h,ld,odd,x,w,d))

/* F = W' d, the transposed matrix */
INLINE void from_fourier_body(const double *W, int m, int h, int ld, int odd, const double *d, size_t w, double *x)
{
  double p[2][4][520];
  memset(p,0,sizeof(p));
  for (int j = 0; j < m; j++, W += ld)
  {
    double (*y)[520] = p[(j+odd) & 1];
    for (int c = 0; c < 4; c++)
    {
      const double t = d[c*w+j];
      for (int i = 0; i < ld; i += 4) ST(y[c]+i, LD(y[c]+i) + t*LD(W+i));
    }
  }
  for (int c = 0; c < 4; c++)
    for (int i = 0; i < h; i++)
    {
      const double u = p[0][c][i], v = p[1][c][i];
      x[c*w+m-i] = u-v; x[c*w+i] = 2*i == m ? 2*u : u+v;
    }
}
KERNEL(from_fourier,(const double *W, int m, int h, int ld, int odd, const double *d, size_t w, double *x),(W,m,h,ld,odd,d,w,x))

/* what the transforms need of n nodes: y, sin(be), the powers and the phases,
 * ld nodes per power; the phases as real parts and ld later imaginary parts */
static void node_tables(int N, size_t n, size_t ld, const double *a, const double *b, const double *c, const double *d,
  double *y, double *s, double *pc, double *ps, double *eg, double *ea, double *cg, double *ca)
{
  for (size_t t = 0; t < ld; t++)
  {
    const size_t i = t < n ? t : 0;
    const double u = sqrt(a[i]*a[i]+d[i]*d[i]), v = sqrt(b[i]*b[i]+c[i]*c[i]), r = sqrt(u*u+v*v);
    const double ur = u > 0 ? a[i]/u : 1, ui = u > 0 ? d[i]/u : 0, vr = v > 0 ? c[i]/v : 1, vi = v > 0 ? b[i]/v : 0;
    y[t] = 2*(v/r)*(v/r); s[t] = 2*(u/r)*(v/r);
    pc[t] = ps[t] = 1; pc[ld+t] = u/r; ps[ld+t] = v/r;
    eg[t] = ea[t] = 1; eg[ld+t] = ea[ld+t] = 0;
    /* ga = arg u + arg v, al = arg u - arg v */
    cg[t] = ur*vr - ui*vi; cg[ld+t] = -(ur*vi + ui*vr);
    ca[t] = ur*vr + ui*vi; ca[ld+t] = -(ui*vr - ur*vi);
  }
  for (size_t j = 2; j <= (size_t)2*N; j++)
    for (size_t t = 0; t < ld; t++) { pc[j*ld+t] = pc[(j-1)*ld+t]*pc[ld+t]; ps[j*ld+t] = ps[(j-1)*ld+t]*ps[ld+t]; }
  for (size_t j = 1; j <= (size_t)N; j++)
    for (size_t t = 0; t < ld; t++)
    {
      const double *g = eg+2*(j-1)*ld+t, *h = ea+2*(j-1)*ld+t;
      eg[2*j*ld+t] = g[0]*cg[t] - g[ld]*cg[ld+t]; eg[(2*j+1)*ld+t] = g[0]*cg[ld+t] + g[ld]*cg[t];
      ea[2*j*ld+t] = h[0]*ca[t] - h[ld]*ca[ld+t]; ea[(2*j+1)*ld+t] = h[0]*ca[ld+t] + h[ld]*ca[t];
    }
}

/* doubles node_tables writes for ld nodes, and the arrays in it */
static size_t tables_size(int N, size_t ld) { return ld*(2 + 2*(2*N+2) + 4*(N+1) + 4); }
typedef struct { double *y, *s, *pc, *ps, *eg, *ea, *cg, *ca; } tables;
static tables split_tables(int N, size_t ld, double *w)
{
  tables t;
  t.y = w; t.s = t.y+ld; t.pc = t.s+ld; t.ps = t.pc+(2*N+2)*ld; t.eg = t.ps+(2*N+2)*ld;
  t.ea = t.eg+2*(N+1)*ld; t.cg = t.ea+2*(N+1)*ld; t.ca = t.cg+2*ld;
  return t;
}
