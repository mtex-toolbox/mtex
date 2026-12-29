/* Three term recursions at several nodes at once: four doubles as one value, the
 * choice of the instruction set at run time, and the two sums over a recursion */
#include <mex.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>
#ifdef _OPENMP
#include <omp.h>
#else
#define omp_get_max_threads() 1
#define omp_get_thread_num() 0
#define omp_get_num_threads() 1
#endif

typedef double vd __attribute__((vector_size(32),aligned(8)));
#define LD(p) (*(const vd*)(p))
#define ST(p,x) (*(vd*)(p) = (x))
#define INLINE static inline __attribute__((always_inline))

/* KERNEL(name,(args),(call)) compiles name_body for AVX2 with FMA and for the
 * default instruction set, and name picks one - not on Windows, where gcc does
 * not align the stack for AVX. WIDE: the registers hold the recursion of 8 nodes */
#if (defined(__x86_64__) && !defined(_WIN32))
#define WIDE (__builtin_cpu_supports("avx2") && __builtin_cpu_supports("fma"))
#define KERNEL(name,args,call) \
  __attribute__((target("avx2,fma"),noinline)) static void name##_avx2 args { name##_body call; } \
  __attribute__((noinline)) static void name##_any args { name##_body call; } \
  static void name args { if (WIDE) name##_avx2 call; else name##_any call; }
#else
#ifdef __x86_64__
#define WIDE 0
#else
#define WIDE 1
#endif
#define KERNEL(name,args,call) static void name args { name##_body call; }
#endif

/* threads worth starting for a number of floating point operations */
static int threads_for(double flops)
{
  const double n = flops/1e5;
  const int m = omp_get_max_threads();
  return n < 2 ? 1 : (n < m ? (int)n : m);
}

#define NB 8                         /* nodes per block */

/* sums below for the half of the nodes */
INLINE void half_sums(const double *T, int K, vd s, vd a, vd E[4], vd O[4])
{
  vd b = {0}, e = {0}, f = {0}, o = {0}, p = {0};
  for (int k = 0; k < K; k++, T += 6)
  {
    e += T[2]*a; f += T[3]*a; o += T[4]*a; p += T[5]*a;
    b = (T[0]*s + T[1])*a - b;
    k++; T += 6;
    if (k >= K) break;
    e += T[2]*b; f += T[3]*b; o += T[4]*b; p += T[5]*b;
    a = (T[0]*s + T[1])*b - a;
  }
  E[0] = e; E[2] = f; O[0] = o; O[2] = p;
}

/* The recursion q_{k+1} = (al_k y + be_k) q_k - q_{k-1}, q_{-1} = 0, at NB nodes y
 * from the seeds q_0 = q, and the sums E = sum_k e_k q_k, O = sum_k o_k q_k with
 * the table T = {al,be,er,ei,or,oi} of K steps */
INLINE void sums(const double *T, int K, const double *y, const double *q, vd E[4], vd O[4])
{
  if (!WIDE)
  {
    half_sums(T,K,LD(y),LD(q),E,O); half_sums(T,K,LD(y+4),LD(q+4),E+1,O+1);
    return;
  }
  const vd s0 = LD(y), s1 = LD(y+4);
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

/* The transposed sums over nb <= 8 blocks of nodes: for every step k
 * acc += {sum q_k er, sum q_k ei, sum q_k or, sum q_k oi} with R = {al,be} */
INLINE void project_body(const double *R, int K, int nb, const double *y, const double *q,
  const double *er, const double *ei, const double *or, const double *oi, double *acc)
{
  double u[8*NB], v[8*NB], *a = u, *b = v;
  memcpy(u,q,nb*NB*sizeof(double)); memset(v,0,nb*NB*sizeof(double));
  for (int k = 0; k < K; k++, R += 2, acc += 4)
  {
    vd e0 = {0}, e1 = {0}, e2 = {0}, e3 = {0}, o0 = {0}, o1 = {0}, o2 = {0}, o3 = {0};
    if (!WIDE) for (int t = 0; t < nb*NB; t += 4)
    {
      const vd a0 = LD(a+t);
      e0 += a0*LD(er+t); e2 += a0*LD(ei+t); o0 += a0*LD(or+t); o2 += a0*LD(oi+t);
      ST(b+t, (R[0]*LD(y+t) + R[1])*a0 - LD(b+t));
    }
    else for (int t = 0; t < nb*NB; t += 8)
    {
      const vd a0 = LD(a+t), a1 = LD(a+t+4);
      e0 += a0*LD(er+t); e1 += a1*LD(er+t+4); e2 += a0*LD(ei+t); e3 += a1*LD(ei+t+4);
      o0 += a0*LD(or+t); o1 += a1*LD(or+t+4); o2 += a0*LD(oi+t); o3 += a1*LD(oi+t+4);
      ST(b+t, (R[0]*LD(y+t) + R[1])*a0 - LD(b+t));
      ST(b+t+4, (R[0]*LD(y+t+4) + R[1])*a1 - LD(b+t+4));
    }
    e0 += e1; e2 += e3; o0 += o1; o2 += o3;
    acc[0] += e0[0]+e0[1]+e0[2]+e0[3]; acc[1] += e2[0]+e2[1]+e2[2]+e2[3];
    acc[2] += o0[0]+o0[1]+o0[2]+o0[3]; acc[3] += o2[0]+o2[1]+o2[2]+o2[3];
    double *c = a; a = b; b = c;
  }
}

KERNEL(project,(const double *R, int K, int nb, const double *y, const double *q, const double *er, const double *ei, const double *or, const double *oi, double *acc),(R,K,nb,y,q,er,ei,or,oi,acc))
