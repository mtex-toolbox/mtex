/* Three term recursions at several nodes at once: VL doubles as one value, the
 * choice of the instruction set at run time, and the two sums over a recursion */
#include <mex.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>
/* the compiler of macOS has no omp.h */
#ifdef _OPENMP
int omp_get_max_threads(void);
int omp_get_thread_num(void);
int omp_get_num_threads(void);
#ifdef __APPLE__
/* empty in the runtime, too, where newer compilers call it but older MATLABs lack it */
void __kmpc_dispatch_deinit(void *loc, int thread) {}
#endif
#else
#define omp_get_max_threads() 1
#define omp_get_thread_num() 0
#define omp_get_num_threads() 1
#endif

/* four, and two on Windows, where gcc would keep four in memory */
#ifdef _WIN32
#define VL 2
#else
#define VL 4
#endif
typedef double vd __attribute__((vector_size(8*VL),aligned(8)));
#define LD(p) (*(const vd*)(p))
#define ST(p,x) (*(vd*)(p) = (x))
#define INLINE static inline __attribute__((always_inline))

/* KERNEL(name,(args),(call)) compiles name_body for AVX2 with FMA and for the
 * default instruction set, and name picks one - not on Windows, where gcc does
 * not align the stack for AVX. WIDE: the registers hold the recursion of 2*VL nodes */
#if (defined(__x86_64__) && !defined(_WIN32))
#define WIDE (__builtin_cpu_supports("avx2") && __builtin_cpu_supports("fma"))
#define KERNEL(name,args,call) \
  __attribute__((target("avx2,fma"),noinline)) static void name##_avx2 args { name##_body call; } \
  __attribute__((noinline)) static void name##_any args { name##_body call; } \
  static void name args { if (WIDE) name##_avx2 call; else name##_any call; }
#else
#define WIDE 1
#define KERNEL(name,args,call) static void name args { name##_body call; }
#endif

/* threads worth starting for a number of floating point operations. On Windows they
 * wait for the next call inside of this file, so it has to stay in memory */
static int threads_for(double flops)
{
#if defined(_OPENMP) && defined(_WIN32)
  if (!mexIsLocked()) mexLock();
#endif
  const double n = flops/1e5;
  const int m = omp_get_max_threads();
  return n < 2 ? 1 : (n < m ? (int)n : m);
}

#define NB 8                         /* nodes per block */
#define NV (NB/VL)                   /* values per block */

INLINE double total(vd x)
{
  double s = 0;
  for (int i = 0; i < VL; i++) s += x[i];
  return s;
}

/* sums below for VL and for 2*VL nodes */
INLINE void sums1(const double *T, int K, vd s, vd a, vd *E, vd *O)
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
  E[0] = e; E[NV] = f; O[0] = o; O[NV] = p;
}
INLINE void sums2(const double *T, int K, vd s0, vd s1, vd a0, vd a1, vd *E, vd *O)
{
  vd b0 = {0}, b1 = {0};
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
  E[0] = e0; E[1] = e1; E[NV] = e2; E[NV+1] = e3;
  O[0] = o0; O[1] = o1; O[NV] = o2; O[NV+1] = o3;
}

/* The recursion q_{k+1} = (al_k y + be_k) q_k - q_{k-1}, q_{-1} = 0, at NB nodes y
 * from the seeds q_0 = q, and the sums E = sum_k e_k q_k, O = sum_k o_k q_k with
 * the table T = {al,be,er,ei,or,oi} of K steps, the real parts before the imaginary */
INLINE void sums(const double *T, int K, const double *y, const double *q, vd E[2*NV], vd O[2*NV])
{
  for (int h = 0; h < NV; h += 2, y += 2*VL, q += 2*VL)
    if (WIDE) sums2(T,K,LD(y),LD(y+VL),LD(q),LD(q+VL),E+h,O+h);
    else { sums1(T,K,LD(y),LD(q),E+h,O+h); sums1(T,K,LD(y+VL),LD(q+VL),E+h+1,O+h+1); }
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
    if (!WIDE) for (int t = 0; t < nb*NB; t += VL)
    {
      const vd a0 = LD(a+t);
      e0 += a0*LD(er+t); e2 += a0*LD(ei+t); o0 += a0*LD(or+t); o2 += a0*LD(oi+t);
      ST(b+t, (R[0]*LD(y+t) + R[1])*a0 - LD(b+t));
    }
    else for (int t = 0; t < nb*NB; t += 2*VL)
    {
      const vd a0 = LD(a+t), a1 = LD(a+t+VL);
      e0 += a0*LD(er+t); e1 += a1*LD(er+t+VL); e2 += a0*LD(ei+t); e3 += a1*LD(ei+t+VL);
      o0 += a0*LD(or+t); o1 += a1*LD(or+t+VL); o2 += a0*LD(oi+t); o3 += a1*LD(oi+t+VL);
      ST(b+t, (R[0]*LD(y+t) + R[1])*a0 - LD(b+t));
      ST(b+t+VL, (R[0]*LD(y+t+VL) + R[1])*a1 - LD(b+t+VL));
    }
    e0 += e1; e2 += e3; o0 += o1; o2 += o3;
    acc[0] += total(e0); acc[1] += total(e2); acc[2] += total(o0); acc[3] += total(o2);
    double *c = a; a = b; b = c;
  }
}

KERNEL(project,(const double *R, int K, int nb, const double *y, const double *q, const double *er, const double *ei, const double *or, const double *oi, double *acc),(R,K,nb,y,q,er,ei,or,oi,acc))
