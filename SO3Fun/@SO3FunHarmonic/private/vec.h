/* four doubles as one value and the choice of the instruction set at run time */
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
 * not align the stack for AVX */
#if (defined(__x86_64__) && !defined(_WIN32))
#define KERNEL(name,args,call) \
  __attribute__((target("avx2,fma"),noinline)) static void name##_avx2 args { name##_body call; } \
  __attribute__((noinline)) static void name##_any args { name##_body call; } \
  static void name args { if (__builtin_cpu_supports("avx2") && __builtin_cpu_supports("fma")) name##_avx2 call; else name##_any call; }
#else
#define KERNEL(name,args,call) static void name args { name##_body call; }
#endif

/* threads worth starting for a number of floating point operations */
static int threads_for(double flops)
{
  const double n = flops/1e5;
  const int m = omp_get_max_threads();
  return n < 2 ? 1 : (n < m ? (int)n : m);
}
