/*
 * Sums over the normalised associated Legendre functions p_n^m(cos t) by the
 * two step recursion of Ishioka (2018). With x = cos t, s = sin t and
 *   x p_n = A_{n+1} p_{n+1} + A_n p_{n-1},   A_n = sqrt((n^2-m^2)/(4n^2-1)),
 * the functions of even n-m are p_{m+2k} = l_k q_k,
 *   q_{k+1} = (al_k s^2 + be_k) q_k - q_{k-1},
 *   al_k = -l_k^2,  be_k = (1-A_n^2-A_{n+1}^2) l_k^2,  l_{k+1} = 1/(l_k A_{n+1} A_{n+2}),
 * with n = m+2k, and those of odd n-m follow from
 *   sum_k f_k p_{m+2k+1} = x sum_k g_k p_{m+2k},
 *   A_{m+2k+1} g_k + A_{m+2k+2} g_{k+1} = f_k.
 * So one step serves two degrees and the directions t and pi-t. A real valued
 * function needs only the orders m >= 0.
 *
 * The seed p_m^m is a power of s down to 1e-560, so q is scaled by 2^SCALE.
 * Orders above order_limit do not contribute.
 */
#include "vec.h"
#define SCALE 800
#define NB 8                         /* directions per block */

/* the largest order with p_n^m(cos t) > 1e-18 for some n <= N */
static int order_limit(int N, double s)
{
  const double m = N*s + 8*cbrt(N+1.0) + 6;
  return m < N ? (int)m : N;
}

/* steps of order m, and where its coefficients start */
static int steps(int N, int m) { return (N-m)/2 + 1; }
static size_t *offsets(int N)
{
  size_t *o = mxMalloc((N+2)*sizeof(size_t));
  o[0] = 0;
  for (int m = 0; m <= N; m++) o[m+1] = o[m] + steps(N,m);
  return o;
}

static double A2(double n, double m) { return (n*n-m*m)/(4*n*n-1); }

/* al, be, l of order m to T, T+w, ... and with f the coefficients of the even
 * and the odd sum behind al, be: T = {al,be,er,ei,or,oi} */
static void recursion(int N, int m, double *T, int w, double *l)
{
  double l2 = 1;                     /* l_k^2 */
  for (int k = 0; k < steps(N,m); k++)
  {
    const double n = m+2*k, a1 = A2(n+1,m);
    T[w*k] = -l2;
    T[w*k+1] = (1-A2(n,m)-a1)*l2;
    l[k] = sqrt(l2);
    l2 = 1/(l2*a1*A2(n+2,m));
  }
}

/* the coefficients (re,im) of f(n) = (fhat(n,m) + conj fhat(n,-m))/2 for part 0,
 * the real part of the function, or (fhat(n,m) - conj fhat(n,-m))/(2i) for part 1 */
static void coefficients(int N, int m, const mxComplexDouble *fhat, int part, double *T, const double *l)
{
  const int K = steps(N,m);
  double gr = 0, gi = 0;
  for (int k = K-1; k >= 0; k--)
    for (int o = 1; o >= 0; o--)
    {
      const size_t n = m+2*k+o;
      double re = 0, im = 0;
      if (n <= (size_t)N)
      {
        const mxComplexDouble a = fhat[n*n+n+m], b = fhat[n*n+n-m];
        if (part == 0) { re = (a.real+b.real)/2; im = (a.imag-b.imag)/2; }
        else           { re = (a.imag+b.imag)/2; im = (b.real-a.real)/2; }
      }
      if (o)
      {
        const double u = sqrt(A2(n+1,m)), d = 1/sqrt(A2(n,m));
        gr = (re - u*gr)*d; gi = (im - u*gi)*d;
        re = gr; im = gi;
      }
      T[6*k+2+2*o] = re*l[k]; T[6*k+3+2*o] = im*l[k];
    }
}

/* the whole table of a function, 6 doubles per step */
static double *synthesis_table(int N, const size_t *off, const mxComplexDouble *fhat, int part, int nt)
{
  double *T = mxMalloc(6*off[N+1]*sizeof(double));
  double *buf = mxMalloc((size_t)nt*(N/2+1)*sizeof(double));
  #pragma omp parallel for schedule(dynamic,8) num_threads(nt)
  for (int m = 0; m <= N; m++)
  {
    double *l = buf + (size_t)omp_get_thread_num()*(N/2+1);
    recursion(N,m,T+6*off[m],6,l);
    coefficients(N,m,fhat,part,T+6*off[m],l);
  }
  mxFree(buf);
  return T;
}

/* E = sum_k e_k q_k and O = sum_k o_k q_k at NB directions */
INLINE void sums(const double *T, int K, const double *s2, const double *q, vd E[4], vd O[4])
{
  const vd s0 = LD(s2), s1 = LD(s2+4);
  vd a0 = LD(q), a1 = LD(q+4), b0 = {0}, b1 = {0};
  vd e0 = {0}, e1 = {0}, e2 = {0}, e3 = {0}, o0 = {0}, o1 = {0}, o2 = {0}, o3 = {0};
  for (int k = 0; k < K; k++, T += 6)
  {
    e0 += T[2]*a0; e1 += T[2]*a1; e2 += T[3]*a0; e3 += T[3]*a1;
    o0 += T[4]*a0; o1 += T[4]*a1; o2 += T[5]*a0; o3 += T[5]*a1;
    b0 = (T[0]*s0 + T[1])*a0 - b0; b1 = (T[0]*s1 + T[1])*a1 - b1;
    k++; T += 6;
    if (k >= K) break;
    e0 += T[2]*b0; e1 += T[2]*b1; e2 += T[3]*b0; e3 += T[3]*b1;
    o0 += T[4]*b0; o1 += T[4]*b1; o2 += T[5]*b0; o3 += T[5]*b1;
    a0 = (T[0]*s0 + T[1])*b0 - a0; a1 = (T[0]*s1 + T[1])*b1 - a1;
  }
  E[0] = e0; E[1] = e1; E[2] = e2; E[3] = e3;
  O[0] = o0; O[1] = o1; O[2] = o2; O[3] = o3;
}

/* seed p_0^0 and its factor from order m to m+1 */
static double seed0(void) { return ldexp(sqrt(0.25/M_PI),SCALE); }
static double seed_factor(int m) { return sqrt((2.0*m+3)/(2.0*m+2)); }

/* values of a real function at nb blocks of directions with cosine c, sine s
 * and phase er + i ei of the azimuth */
INLINE void eval_nodes_body(int N, const size_t *off, const double *T, int nb,
  const double *c, const double *s, const double *er, const double *ei, double *f)
{
  double s2[8*NB], q[8*NB], pr[8*NB], pi[8*NB], smax[8];
  for (int b = 0; b < nb; b++) smax[b] = 0;
  for (int t = 0; t < nb*NB; t++)
  {
    s2[t] = s[t]*s[t]; q[t] = seed0(); pr[t] = 1; pi[t] = 0; f[t] = 0;
    if (s[t] > smax[t/NB]) smax[t/NB] = s[t];
  }
  int lim[8];
  for (int b = 0; b < nb; b++) lim[b] = order_limit(N,smax[b]);
  for (int m = 0; m <= N; m++)
  {
    const double w = ldexp(m ? 2 : 1,-SCALE), sf = seed_factor(m);
    int busy = 0;
    for (int b = 0; b < nb; b++)
    {
      if (m > lim[b]) continue;
      busy = 1;
      vd E[4], O[4];
      sums(T+6*off[m],steps(N,m),s2+b*NB,q+b*NB,E,O);
      for (int h = 0; h < 2; h++)
      {
        const int t = b*NB+4*h;
        const vd x = LD(c+t), u = LD(pr+t), v = LD(pi+t), cr = LD(er+t), ci = LD(ei+t);
        ST(f+t, LD(f+t) + w*(u*(E[h]+x*O[h]) - v*(E[2+h]+x*O[2+h])));
        ST(pr+t, u*cr - v*ci); ST(pi+t, u*ci + v*cr);
        ST(q+t, LD(q+t)*LD(s+t)*sf);
      }
    }
    if (!busy) break;
  }
}
KERNEL(eval_nodes,(int N, const size_t *off, const double *T, int nb, const double *c, const double *s, const double *er, const double *ei, double *f),(N,off,T,nb,c,s,er,ei,f))

/* E(m), O(m) of a real function at one block of colatitudes for all orders, as
 * F(t,m) = E + x O into g and F(pi-t,m) = E - x O into h, ld apart per order */
INLINE void eval_rings_body(int N, const size_t *off, const double *T,
  const double *c, const double *s, size_t ld, mxComplexDouble *const g[NB], mxComplexDouble *const h[NB])
{
  double s2[NB], q[NB], a[4][NB], smax = 0;
  for (int t = 0; t < NB; t++) { s2[t] = s[t]*s[t]; q[t] = seed0(); if (s[t] > smax) smax = s[t]; }
  const int lim = order_limit(N,smax);
  const double w = ldexp(1,-SCALE);
  for (int m = 0; m <= lim; m++)
  {
    vd E[4], O[4];
    sums(T+6*off[m],steps(N,m),s2,q,E,O);
    const double sf = seed_factor(m);
    for (int i = 0; i < 2; i++)
    {
      const vd x = LD(c+4*i);
      ST(a[0]+4*i, w*(E[i]+x*O[i])); ST(a[1]+4*i, w*(E[2+i]+x*O[2+i]));
      ST(a[2]+4*i, w*(E[i]-x*O[i])); ST(a[3]+4*i, w*(E[2+i]-x*O[2+i]));
      ST(q+4*i, LD(q+4*i)*LD(s+4*i)*sf);
    }
    for (int t = 0; t < NB; t++)
    {
      g[t][ld*m].real = a[0][t]; g[t][ld*m].imag = a[1][t];
      h[t][ld*m].real = a[2][t]; h[t][ld*m].imag = a[3][t];
    }
  }
}
KERNEL(eval_rings,(int N, const size_t *off, const double *T, const double *c, const double *s, size_t ld, mxComplexDouble *const g[NB], mxComplexDouble *const h[NB]),(N,off,T,c,s,ld,g,h))

/* the transposed sums: acc += {sum q zr, sum q zi, sum q yr, sum q yi} for every
 * step over nb blocks of directions, R = {al,be}, q the seeds */
INLINE void project_body(const double *R, int K, int nb, const double *s2, const double *q,
  const double *zr, const double *zi, const double *yr, const double *yi, double *acc)
{
  double u[8*NB], v[8*NB], *a = u, *b = v;
  memcpy(u,q,nb*NB*sizeof(double)); memset(v,0,nb*NB*sizeof(double));
  for (int k = 0; k < K; k++, R += 2, acc += 4)
  {
    vd e0 = {0}, e1 = {0}, e2 = {0}, e3 = {0}, o0 = {0}, o1 = {0}, o2 = {0}, o3 = {0};
    for (int t = 0; t < nb*NB; t += 8)
    {
      const vd a0 = LD(a+t), a1 = LD(a+t+4);
      e0 += a0*LD(zr+t); e1 += a1*LD(zr+t+4); e2 += a0*LD(zi+t); e3 += a1*LD(zi+t+4);
      o0 += a0*LD(yr+t); o1 += a1*LD(yr+t+4); o2 += a0*LD(yi+t); o3 += a1*LD(yi+t+4);
      ST(b+t, (R[0]*LD(s2+t) + R[1])*a0 - LD(b+t));
      ST(b+t+4, (R[0]*LD(s2+t+4) + R[1])*a1 - LD(b+t+4));
    }
    e0 += e1; e2 += e3; o0 += o1; o2 += o3;
    acc[0] += e0[0]+e0[1]+e0[2]+e0[3]; acc[1] += e2[0]+e2[1]+e2[2]+e2[3];
    acc[2] += o0[0]+o0[1]+o0[2]+o0[3]; acc[3] += o2[0]+o2[1]+o2[2]+o2[3];
    double *c = a; a = b; b = c;
  }
}

/* adjoint of eval_nodes: adds the contribution of the values y to acc */
INLINE void adjoint_nodes_body(int N, const size_t *off, const double *R, int nb, const double *c, const double *s,
  const double *er, const double *ei, const double *y, double *acc)
{
  double s2[8*NB], q[8*NB], zr[8*NB], zi[8*NB], yr[8*NB], yi[8*NB], smax = 0;
  for (int t = 0; t < nb*NB; t++)
  {
    s2[t] = s[t]*s[t]; q[t] = seed0(); zr[t] = y[t]; zi[t] = 0;
    if (s[t] > smax) smax = s[t];
  }
  const int lim = order_limit(N,smax);
  for (int m = 0; m <= lim; m++)
  {
    for (int t = 0; t < nb*NB; t += 4) { ST(yr+t, LD(c+t)*LD(zr+t)); ST(yi+t, LD(c+t)*LD(zi+t)); }
    project_body(R+2*off[m],steps(N,m),nb,s2,q,zr,zi,yr,yi,acc+4*off[m]);
    const double sf = seed_factor(m);
    for (int t = 0; t < nb*NB; t += 4)
    {
      const vd u = LD(zr+t), v = LD(zi+t), cr = LD(er+t), ci = LD(ei+t);
      ST(zr+t, u*cr + v*ci); ST(zi+t, v*cr - u*ci);
      ST(q+t, LD(q+t)*LD(s+t)*sf);
    }
  }
}
KERNEL(adjoint_nodes,(int N, const size_t *off, const double *R, int nb, const double *c, const double *s, const double *er, const double *ei, const double *y, double *acc),(N,off,R,nb,c,s,er,ei,y,acc))

/* adjoint of eval_rings for one order m and all nb blocks of colatitudes, q the seeds */
KERNEL(project,(const double *R, int K, int nb, const double *s2, const double *q, const double *zr, const double *zi, const double *yr, const double *yi, double *acc),(R,K,nb,s2,q,zr,zi,yr,yi,acc))

/* the coefficients of order m and of order -m of a real function from acc */
static void finish(int N, int m, const double *acc, const double *l, mxComplexDouble *fhat)
{
  const double w = ldexp(1,-SCALE);
  double hr = 0, hi = 0;
  for (int k = 0; k < steps(N,m); k++)
    for (int o = 0; o < 2; o++)
    {
      const size_t n = m+2*k+o;
      if (n > (size_t)N) return;
      double re = w*l[k]*acc[4*k+2*o], im = w*l[k]*acc[4*k+2*o+1];
      if (o)
      {
        const double u = sqrt(A2(n-1,m)), d = 1/sqrt(A2(n,m));
        hr = (re - u*hr)*d; hi = (im - u*hi)*d;
        re = hr; im = hi;
      }
      fhat[n*n+n+m].real = re; fhat[n*n+n+m].imag = im;
      fhat[n*n+n-m].real = re; fhat[n*n+n-m].imag = m ? -im : im;
    }
}
