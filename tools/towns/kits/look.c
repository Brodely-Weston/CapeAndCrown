// Stage 2.47: for check_kits.py. A whole building looked at from all round. Triangles as floats [n][9], y up.
#include <math.h>
#include <stdlib.h>
#include <string.h>
#define DOT(a,b) ((a)[0]*(b)[0]+(a)[1]*(b)[1]+(a)[2]*(b)[2])
// one view along d (from the eye into the picture), px metres to a dot. who[w*h]: the triangle seen (-1: none), back[w*h]: 1 where it is its back that is turned to us. Nothing lower than `low` is drawn. Returns w*h, or 0 if it will not fit.
int view(const float*T,int n,const float*d,float px,float low,int most,int*W,int*H,int*who,unsigned char*back,float*Z,float*org){
  float u[3],v[3],q[3]={0,1,0};if(fabsf(d[1])>.95f){q[1]=0;q[0]=1;}u[0]=d[1]*q[2]-d[2]*q[1];u[1]=d[2]*q[0]-d[0]*q[2];u[2]=d[0]*q[1]-d[1]*q[0];float l=sqrtf(DOT(u,u));for(int i=0;i<3;i++)u[i]/=l;v[0]=u[1]*d[2]-u[2]*d[1];v[1]=u[2]*d[0]-u[0]*d[2];v[2]=u[0]*d[1]-u[1]*d[0];
  float a0=1e9,a1=-1e9,b0=1e9,b1=-1e9;for(int i=0;i<3*n;i++){float a=DOT(T+3*i,u),b=DOT(T+3*i,v);a0=fminf(a0,a);a1=fmaxf(a1,a);b0=fminf(b0,b);b1=fmaxf(b1,b);}
  int w=(int)((a1-a0)/px)+3,h=(int)((b1-b0)/px)+3;if((long)w*h>most)return 0;*W=w;*H=h;for(int i=0;i<w*h;i++){who[i]=-1;back[i]=0;Z[i]=1e9;}a0-=px;b0-=px;org[0]=a0;org[1]=b0;
  for(int t=0;t<n;t++){float A[3],B[3],C[3],Y[3];for(int k=0;k<3;k++){const float*p=T+9*t+3*k;A[k]=(DOT(p,u)-a0)/px;B[k]=(DOT(p,v)-b0)/px;C[k]=DOT(p,d);Y[k]=p[1];}
    float ar=(A[1]-A[0])*(B[2]-B[0])-(A[2]-A[0])*(B[1]-B[0]);if(fabsf(ar)<1e-6f)continue;int bk=ar<0;        // (u,v,-d) is right-handed: anticlockwise to the eye = its front
    int x0=(int)ceilf(fminf(A[0],fminf(A[1],A[2]))-.5f),x1=(int)floorf(fmaxf(A[0],fmaxf(A[1],A[2]))-.5f),y0=(int)ceilf(fminf(B[0],fminf(B[1],B[2]))-.5f),y1=(int)floorf(fmaxf(B[0],fmaxf(B[1],B[2]))-.5f);
    if(x0<0)x0=0;if(y0<0)y0=0;if(x1>=w)x1=w-1;if(y1>=h)y1=h-1;
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){float X=x+.5f,YY=y+.5f;float e1=((A[2]-A[1])*(YY-B[1])-(B[2]-B[1])*(X-A[1]))/ar,e2=((A[0]-A[2])*(YY-B[2])-(B[0]-B[2])*(X-A[2]))/ar,e3=1-e1-e2;if(e1<-1e-4f||e2<-1e-4f||e3<-1e-4f)continue;
      if(e1*Y[0]+e2*Y[1]+e3*Y[2]<low)continue;float z=e1*C[0]+e2*C[1]+e3*C[2]+(bk?.004f:0);int i=y*w+x;if(z<Z[i]){Z[i]=z;who[i]=t;back[i]=bk;}}}
  return w*h;}
// rays: o[m][3], d[m][3] -> hit[m]: triangle or -1, dist[m], bk[m]
void rays(const float*T,int n,const float*o,const float*d,int m,int*hit,float*dist,unsigned char*bk){
  for(int r=0;r<m;r++){const float*O=o+3*r,*D=d+3*r;float best=1e9;hit[r]=-1;bk[r]=0;for(int t=0;t<n;t++){const float*p=T+9*t;float e1[3],e2[3],h[3],s[3],q[3];for(int k=0;k<3;k++){e1[k]=p[3+k]-p[k];e2[k]=p[6+k]-p[k];s[k]=O[k]-p[k];}
    h[0]=D[1]*e2[2]-D[2]*e2[1];h[1]=D[2]*e2[0]-D[0]*e2[2];h[2]=D[0]*e2[1]-D[1]*e2[0];float a=DOT(e1,h);if(fabsf(a)<1e-9f)continue;float f=1/a,uu=f*DOT(s,h);if(uu<-1e-5f||uu>1.00001f)continue;q[0]=s[1]*e1[2]-s[2]*e1[1];q[1]=s[2]*e1[0]-s[0]*e1[2];q[2]=s[0]*e1[1]-s[1]*e1[0];float vv=f*DOT(D,q);if(vv<-1e-5f||uu+vv>1.00001f)continue;float z=f*DOT(e2,q);if(z>1e-3f&&z<best){best=z;hit[r]=t;bk[r]=a<0;}}dist[r]=best;}}
