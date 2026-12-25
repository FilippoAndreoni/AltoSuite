#include <IOKit/IOKitLib.h>
#include <mach/mach.h>
#include <sys/sysctl.h>
#include <math.h>
#include <string.h>
typedef struct {
 uint32_t key;
 uint8_t reserved[24];
 uint32_t length, format;
 uint8_t attr[4], result,status,command;
 uint32_t arg;
 uint8_t data[32];
} ReadPacket;
static inline io_connect_t openSensors(void) {
 io_service_t s=IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
 io_connect_t conn=0;
 if(s){IOServiceOpen(s,mach_task_self(),0,&conn);IOObjectRelease(s);}
 return conn;
}
static inline double sensor(io_connect_t c, const char* name) {
 if(!c || strlen(name)!=4) return NAN;
 ReadPacket in={0},out={0};
 for(int i=0;i<4;i++)in.key=(in.key<<8)|name[i];
 for(int pass=0;pass<2;pass++){
  size_t n=sizeof(out);
  in.command=pass ? 5:9;
  if(IOConnectCallStructMethod(c,2,&in,sizeof(in),&out,&n) || out.result) return NAN;
  if(!pass){in.length=out.length;in.format=out.format;if(!in.length || in.length>32)return NAN;}
 }
 uint16_t v=out.data[0]*256+out.data[1];
 switch(in.format){
  case 0x666c7420: {float f;memcpy(&f,out.data,4);return f;}
  case 0x73703738:return (int16_t)v/256.;
  case 0x66706532:return v/4.;
  case 0x75693820:return out.data[0];
  case 0x75693136:return v;
  default:return NAN;
 }
}
typedef struct {double used,compressed,wired,swap;int pressure;double cores[32];int count;double cpu;} SystemInfo;
static inline SystemInfo metrics(void) {
 SystemInfo r={0};
 static natural_t prev[32][4];
 natural_t n=0;
 processor_info_array_t info=NULL;
 mach_msg_type_number_t size=0;
 mach_port_t host=mach_host_self();
 if(host_processor_info(host,PROCESSOR_CPU_LOAD_INFO,&n,&info,&size)==KERN_SUCCESS){
  r.count=n>32?32:n;
  for(int i=0;i<r.count;i++){
   double busy=0,total=0;
   for(int j=0;j<4;j++){
    natural_t value=info[4*i+j],delta=value-prev[i][j];prev[i][j]=value;
    total+=delta;if(j!=CPU_STATE_IDLE)busy+=delta;
   }
   r.cores[i]=total?busy*100/total:0;r.cpu+=r.cores[i];
  }
  if(r.count)r.cpu/=r.count;
  vm_deallocate(mach_task_self(),(vm_address_t)info,size*sizeof(integer_t));
 }
 vm_statistics64_data_t vm={0};
 size=HOST_VM_INFO64_COUNT;
 if(host_statistics64(host,HOST_VM_INFO64,(host_info64_t)&vm,&size)==KERN_SUCCESS){
  double pg=vm_page_size/1073741824.;
  r.wired=vm.wire_count*pg;r.compressed=vm.compressor_page_count*pg;
  r.used=r.wired+r.compressed+pg*((double)vm.active_count+vm.inactive_count+vm.speculative_count-vm.external_page_count-vm.purgeable_count);
 }
 mach_port_deallocate(mach_task_self(),host);
 struct xsw_usage sw={0};size_t len=sizeof(sw);
 if(!sysctlbyname("vm.swapusage",&sw,&len,NULL,0))r.swap=sw.xsu_used/1073741824.;
 len=sizeof(r.pressure);sysctlbyname("kern.memorystatus_vm_pressure_level",&r.pressure,&len,NULL,0);
 return r;
}
typedef struct { double cpu,gpu,hot; } Temperature;
Temperature readTemperatures(void);
#include "../Shared/Processes.h"
