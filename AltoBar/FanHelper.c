// One temporary fan session. No arbitrary sensor keys, paths or shell commands.
#include "Sensors.h"
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <sys/stat.h>
#include <time.h>
#include <uuid/uuid.h>

static volatile sig_atomic_t quit;
static void stop(int unused){quit=1;}
static io_connect_t port;

#ifndef SIMULATE
static double readKey(const char *k){return sensor(port,k);}
static int sendValue(int mode, float target){
 ReadPacket in={0},out={0};
 in.key=mode ? 0x46304d64 : 0x46305467; // F0Md or F0Tg
 in.command=9;
 size_t n=sizeof(out);
 if(IOConnectCallStructMethod(port,2,&in,sizeof(in),&out,&n)||out.result||
    out.format!=(mode?0x75693820:0x666c7420)||out.length!=(mode?1:4))return 0;
 in.length=out.length;in.format=out.format;in.command=6;
 if(mode)in.data[0]=(target==1);else memcpy(in.data,&target,sizeof(target));
 n=sizeof(out);
 return !IOConnectCallStructMethod(port,2,&in,sizeof(in),&out,&n)&&!out.result;
}
#else
static double mode,goal=1200;
static double readKey(const char *k){
 if(!strcmp(k,"F0Md"))return mode;
 if(!strcmp(k,"F0Tg"))return goal;
 return 1200;
}
static int sendValue(int isMode,float value){if(isMode)mode=value;else goal=value;return 1;}
#endif
static int restore(void){
 for(int i=0;i<4;i++){
  if(readKey("F0Md")==0)return 1;
  sendValue(1,0);usleep(100000);
 }
 return readKey("F0Md")==0;
}
static int safe(Temperature t,double rpm,double lo,double hi,long requested){
 return isfinite(t.hot)&&t.hot>0&&t.hot<85&&isfinite(t.gpu)&&t.gpu>0&&t.gpu<85&&
   isfinite(rpm)&&rpm>0&&lo>0&&lo<hi&&hi<=20000&&requested>=lo&&requested<=hi;
}
static int setRPM(long rpm){
 if(!sendValue(0,rpm))return 0;
 usleep(300000);
 return readKey("F0Md")==1 && fabs(readKey("F0Tg")-rpm)<3;
}
#ifndef SIMULATE
int main(int argc,char **argv){
 char model[64]={0};size_t len=sizeof(model);
 if(argc!=3||geteuid()!=0||sysctlbyname("hw.model",model,&len,NULL,0)||strcmp(model,"MacBookPro17,1"))return 2;
 port=openSensors();
 if(!port||readKey("FNum")!=1)return 2;
 if(!strcmp(argv[1],"auto"))return restore()?0:3;
 uuid_t uuid;
 if(uuid_parse(argv[1],uuid)||readKey("F0Md")!=0)return 2;
 char path[128];snprintf(path,sizeof(path),"/private/tmp/altobar-%s",argv[1]);
 uid_t owner=(uid_t)strtoul(argv[2],NULL,10);
 double lo=readKey("F0Mn"),hi=readKey("F0Mx");
 signal(SIGHUP,stop);signal(SIGINT,stop);signal(SIGTERM,stop);signal(SIGPIPE,stop);
 time_t start=time(NULL),changed=start;
 int armed=0,ok=0;long last=0;
 while(!quit){
  struct stat st;time_t now=time(NULL);
  if(lstat(path,&st)||!S_ISREG(st.st_mode)||st.st_uid!=owner||st.st_nlink!=1||
     now<start||now-start>=600||st.st_mtime>now||now-st.st_mtime>=12)break;
  long speed=st.st_size;
  double rpm=readKey("F0Ac");
  Temperature t=readTemperatures();
  if(!safe(t,rpm,lo,hi,speed)||quit||readKey("F0Md")!=armed)break;
  if(!armed){
   armed=1;
   if(!sendValue(1,1))break;
  }
  if(speed!=last){
   if(!setRPM(speed))break;
   last=speed;changed=now;
   if(!ok){puts("RUNNING");fflush(stdout);ok=1;}
  }
  double target=readKey("F0Tg");
  if(!isfinite(target)||fabs(target-last)>=3||(now-changed>15&&rpm<0.7*last))break;
  usleep(500000);
 }
 if(armed&&!restore()){puts("RESTORE_FAILED");return 3;}
 return ok?0:1;
}
#else
#include <assert.h>
int main(void){
 Temperature t={50,55,60};
 assert(safe(t,1210,1199,7199,3000));
 assert(!safe(t,1210,1199,7199,0)&&!safe(t,1210,1199,7199,8000));
 t.hot=86;assert(!safe(t,1210,1199,7199,3000));
 t.hot=NAN;assert(!safe(t,1210,1199,7199,3000));
 assert(sendValue(1,1)&&setRPM(3200)&&restore()&&mode==0);
 puts("Fan simulation OK");
}
#endif
