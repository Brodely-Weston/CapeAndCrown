// Stage 2.46: for check_shapes.py. Triangles as floats [n][9].
#include <math.h>
#include <stdlib.h>
#include <string.h>
typedef struct{float x,y,z;}V;
static V sub(V a,V b){V r={a.x-b.x,a.y-b.y,a.z-b.z};return r;} static V add(V a,V b){V r={a.x+b.x,a.y+b.y,a.z+b.z};return r;} static V mul(V a,float k){V r={a.x*k,a.y*k,a.z*k};return r;}
static float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;} static V cross(V a,V b){V r={a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};return r;}
static float cl(float v){return v<0?0:v>1?1:v;}
static float ss(V p,V q,V r,V s){ // squared distance of two segments
  V d1=sub(q,p),d2=sub(s,r),w=sub(p,r);float a=dot(d1,d1),e=dot(d2,d2),f=dot(d2,w),S,T;
  if(a<1e-12f){S=0;T=e<1e-12f?0:cl(f/e);}else{float c=dot(d1,w);if(e<1e-12f){T=0;S=cl(-c/a);}else{float b=dot(d1,d2),D=a*e-b*b;S=D>1e-12f?cl((b*f-c*e)/D):0;T=(b*S+f)/e;if(T<0){T=0;S=cl(-c/a);}else if(T>1){T=1;S=cl((b-c)/a);}}}
  V g=sub(add(p,mul(d1,S)),add(r,mul(d2,T)));return dot(g,g);}
static float pt(V p,const V*t){ // squared, to the inside of the triangle only
  V e=sub(t[1],t[0]),f=sub(t[2],t[0]),n=cross(e,f);float L=dot(n,n);if(L<1e-14f)return 1e9f;float h=dot(sub(p,t[0]),n);V q=sub(p,mul(n,h/L));
  for(int i=0;i<3;i++)if(dot(cross(sub(t[(i+1)%3],t[i]),sub(q,t[i])),n)<0)return 1e9f;return h*h/L;}
static int hit(V o,V d,const V*t,float*T){V e1=sub(t[1],t[0]),e2=sub(t[2],t[0]),h=cross(d,e2);float a=dot(e1,h);if(fabsf(a)<1e-10f)return 0;float f=1/a;V s=sub(o,t[0]);float u=f*dot(s,h);if(u<0||u>1)return 0;V q=cross(s,e1);float v=f*dot(d,q);if(v<0||u+v>1)return 0;*T=f*dot(e2,q);return 1;}
static float tt(const V*a,const V*b){float m=1e9f,k;for(int i=0;i<3;i++)for(int j=0;j<3;j++){k=ss(a[i],a[(i+1)%3],b[j],b[(j+1)%3]);if(k<m)m=k;}
  for(int i=0;i<3;i++){k=pt(a[i],b);if(k<m)m=k;k=pt(b[i],a);if(k<m)m=k;float T;if(hit(a[i],sub(a[(i+1)%3],a[i]),b,&T)&&T>=0&&T<=1)return 0;if(hit(b[i],sub(b[(i+1)%3],b[i]),a,&T)&&T>=0&&T<=1)return 0;}return m;}
static void bx(const V*t,int n,V*lo,V*hi){*lo=*hi=t[0];for(int i=1;i<3*n;i++){lo->x=fminf(lo->x,t[i].x);lo->y=fminf(lo->y,t[i].y);lo->z=fminf(lo->z,t[i].z);hi->x=fmaxf(hi->x,t[i].x);hi->y=fmaxf(hi->y,t[i].y);hi->z=fmaxf(hi->z,t[i].z);}}
static float bd(V al,V ah,V bl,V bh){float x=fmaxf(0,fmaxf(al.x-bh.x,bl.x-ah.x)),y=fmaxf(0,fmaxf(al.y-bh.y,bl.y-ah.y)),z=fmaxf(0,fmaxf(al.z-bh.z,bl.z-ah.z));return x*x+y*y+z*z;}
// T: tris sorted by component; at[c..c+1]; D[c*c]: distance between every two (up to far)
void apart(const float*T_,const int*at,int c,float far_,float*D){const V*T=(const V*)T_;V*L=malloc(2*c*sizeof(V)),*H=L+c;int n=at[c];V*l=malloc(2*n*sizeof(V)),*h=l+n;for(int i=0;i<n;i++)bx(T+3*i,1,l+i,h+i);
  for(int i=0;i<c;i++)bx(T+3*at[i],at[i+1]-at[i],L+i,H+i);
  for(int i=0;i<c;i++){D[i*c+i]=0;for(int j=i+1;j<c;j++){float m=far_*far_;if(bd(L[i],H[i],L[j],H[j])<m)for(int a=at[i];a<at[i+1]&&m>0;a++){if(bd(l[a],h[a],L[j],H[j])>=m)continue;for(int b=at[j];b<at[j+1];b++){if(bd(l[a],h[a],l[b],h[b])>=m)continue;float k=tt(T+3*a,T+3*b);if(k<m)m=k;}}
    if(m>0){ // one wholly within the other?
      for(int q=0;q<2;q++){int A=q?j:i,B=q?i:j;V o=T[3*at[A]],d={.0123f,.0317f,1};int k=0;if(o.x<L[B].x||o.y<L[B].y||o.z<L[B].z||o.x>H[B].x||o.y>H[B].y||o.z>H[B].z)continue;for(int b=at[B];b<at[B+1];b++){float t;if(hit(o,d,T+3*b,&t)&&t>0)k++;}if(k&1)m=0;}}
    D[i*c+j]=D[j*c+i]=sqrtf(m);}}free(L);free(l);}
// faces in one plane (within near_), looking the same way, over one another, that can be seen. out: [i,j,area]... returns how many
static float clip(float P[][2],int n,float Q[][2]){float a[16][2],b[16][2];memcpy(a,P,n*8);for(int i=0;i<3;i++){float*u=Q[i],*v=Q[(i+1)%3],ex=v[0]-u[0],ey=v[1]-u[1];int m=0;for(int j=0;j<n;j++){float*p=a[j],*q=a[(j+1)%n],s=ex*(p[1]-u[1])-ey*(p[0]-u[0]),t=ex*(q[1]-u[1])-ey*(q[0]-u[0]);if(s>=0){b[m][0]=p[0];b[m++][1]=p[1];}if((s>0)!=(t>0)&&s!=t){float k=s/(s-t);b[m][0]=p[0]+k*(q[0]-p[0]);b[m++][1]=p[1]+k*(q[1]-p[1]);}}n=m;memcpy(a,b,m*8);if(!n)return 0;}
  float A=0;for(int i=0;i<n;i++)A+=a[i][0]*a[(i+1)%n][1]-a[(i+1)%n][0]*a[i][1];return fabsf(A)/2;}
int doubled(const float*T_,int n,float near_,float least,float*out,int most){const V*T=(const V*)T_;V*N=malloc(n*sizeof(V)),*l=malloc(2*n*sizeof(V)),*h=l+n;int c=0;for(int i=0;i<n;i++){V k=cross(sub(T[3*i+1],T[3*i]),sub(T[3*i+2],T[3*i]));float L=sqrtf(dot(k,k));N[i]=L>1e-7f?mul(k,1/L):mul(k,0);bx(T+3*i,1,l+i,h+i);}
  static const float R[13][3]={{0,0,1},{.7,0,1},{-.7,0,1},{0,.7,1},{0,-.7,1},{.6,.6,1},{-.6,.6,1},{.6,-.6,1},{-.6,-.6,1},{2,0,1},{-2,0,1},{0,2,1},{0,-2,1}};
  for(int i=0;i<n&&c<most;i++)for(int j=i+1;j<n&&c<most;j++){if(dot(N[i],N[j])<.9995f||bd(l[i],h[i],l[j],h[j])>near_*near_)continue;int ok=1;for(int k=0;k<3;k++)if(fabsf(dot(sub(T[3*j+k],T[3*i]),N[i]))>near_)ok=0;if(!ok)continue;
    V a=fabsf(N[i].y)<.9f?(V){0,1,0}:(V){1,0,0},u=cross(N[i],a);u=mul(u,1/sqrtf(dot(u,u)));V v=cross(N[i],u);float P[3][2],Q[3][2];for(int k=0;k<3;k++){P[k][0]=dot(T[3*i+k],u);P[k][1]=dot(T[3*i+k],v);Q[k][0]=dot(T[3*j+k],u);Q[k][1]=dot(T[3*j+k],v);}
    float A=clip(P,3,Q);if(A<least)continue;
    // a place in both: the middle of the smaller, pulled toward the other
    V m=add(add(T[3*i],T[3*i+1]),T[3*i+2]),w=add(add(T[3*j],T[3*j+1]),T[3*j+2]);float ai=0,aj=0;V x=cross(sub(T[3*i+1],T[3*i]),sub(T[3*i+2],T[3*i]));ai=dot(x,x);x=cross(sub(T[3*j+1],T[3*j]),sub(T[3*j+2],T[3*j]));aj=dot(x,x);V p=mul(ai<aj?m:w,1.f/3);
    V o=add(p,mul(N[i],near_+.004f));int seen=0;for(int r=0;r<13&&!seen;r++){V d=add(add(mul(u,R[r][0]),mul(v,R[r][1])),mul(N[i],R[r][2]));int b=0;for(int k=0;k<n&&!b;k++){float t;if(hit(o,d,T+3*k,&t)&&t>1e-4f&&t<2)b=1;}seen=!b;}
    if(seen){out[3*c]=i;out[3*c+1]=j;out[3*c+2]=A;c++;}}
  free(N);free(l);return c;}

// the nearest two points of two lots of triangles: out[0..2] on a, out[3..5] on b; returns how far apart
static float ssp(V p,V q,V r,V s,V*x,V*y){V d1=sub(q,p),d2=sub(s,r),w=sub(p,r);float a=dot(d1,d1),e=dot(d2,d2),f=dot(d2,w),S=0,T=0;if(a<1e-12f)T=e<1e-12f?0:cl(f/e);else{float c=dot(d1,w);if(e<1e-12f)S=cl(-c/a);else{float b=dot(d1,d2),D=a*e-b*b;S=D>1e-12f?cl((b*f-c*e)/D):0;T=(b*S+f)/e;if(T<0){T=0;S=cl(-c/a);}else if(T>1){T=1;S=cl((b-c)/a);}}}*x=add(p,mul(d1,S));*y=add(r,mul(d2,T));V g=sub(*x,*y);return dot(g,g);}
float nearest(const float*A_,int na,const float*B_,int nb,float*out){const V*A=(const V*)A_,*B=(const V*)B_;float m=1e9f;V x,y,bx_=A[0],by_=B[0];
  for(int i=0;i<na;i++)for(int j=0;j<nb;j++){const V*a=A+3*i,*b=B+3*j;V al,ah,bl,bh;bx(a,1,&al,&ah);bx(b,1,&bl,&bh);if(bd(al,ah,bl,bh)>=m)continue;float k;
    for(int p=0;p<3;p++)for(int q=0;q<3;q++){k=ssp(a[p],a[(p+1)%3],b[q],b[(q+1)%3],&x,&y);if(k<m){m=k;bx_=x;by_=y;}}
    for(int p=0;p<3;p++){k=pt(a[p],b);if(k<m){m=k;V n=cross(sub(b[1],b[0]),sub(b[2],b[0]));bx_=a[p];by_=sub(a[p],mul(n,dot(sub(a[p],b[0]),n)/dot(n,n)));}k=pt(b[p],a);if(k<m){m=k;V n=cross(sub(a[1],a[0]),sub(a[2],a[0]));by_=b[p];bx_=sub(b[p],mul(n,dot(sub(b[p],a[0]),n)/dot(n,n)));}}}
  out[0]=bx_.x;out[1]=bx_.y;out[2]=bx_.z;out[3]=by_.x;out[4]=by_.y;out[5]=by_.z;return sqrtf(m);}
