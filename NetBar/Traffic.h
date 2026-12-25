#include <sys/sysctl.h>
#include <net/route.h>
#include <net/if.h>
#include <ifaddrs.h>
#include <arpa/inet.h>
#include <stdlib.h>
#include <string.h>
typedef struct { uint64_t down,up; int valid; } NetCount;
static inline NetCount sampleTraffic(const char *name) {
 NetCount result={0};
 unsigned index=if_nametoindex(name);
 if(!index)return result;
 int mib[]={CTL_NET,PF_ROUTE,0,0,NET_RT_IFLIST2,0};
 size_t size=0;
 if(sysctl(mib,6,NULL,&size,NULL,0)||!size)return result;
 char *buf=malloc(size);
 if(!buf)return result;
 if(!sysctl(mib,6,buf,&size,NULL,0)){
  for(size_t offset=0;offset+sizeof(struct if_msghdr)<=size;){
   const struct if_msghdr2 *p=(const void *)(buf+offset);
   if(!p->ifm_msglen||offset+p->ifm_msglen>size)break;
   if(p->ifm_type==RTM_IFINFO2 && p->ifm_index==index && p->ifm_msglen>=sizeof(*p)){
    result.down=p->ifm_data.ifi_ibytes;
    result.up=p->ifm_data.ifi_obytes;
    result.valid=1;
    break;
   }
   offset+=p->ifm_msglen;
  }
 }
 free(buf);
 return result;
}
#include "../Shared/Processes.h"
