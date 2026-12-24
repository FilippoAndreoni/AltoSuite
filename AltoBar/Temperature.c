#include "Sensors.h"
#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>
Temperature readTemperatures(void) {
 static CFTypeRef client=NULL;
 static CFArrayRef services=NULL;
 static CFTypeRef (*event)(CFTypeRef,int,int,int);
 static double (*value)(CFTypeRef,int);
 static int group[256];
 Temperature ret={NAN,NAN,NAN};
 if(!services){
  CFTypeRef (*create)(CFAllocatorRef)=dlsym(RTLD_DEFAULT,"IOHIDEventSystemClientCreate");
  void (*match)(CFTypeRef,CFDictionaryRef)=dlsym(RTLD_DEFAULT,"IOHIDEventSystemClientSetMatching");
  CFArrayRef (*list)(CFTypeRef)=dlsym(RTLD_DEFAULT,"IOHIDEventSystemClientCopyServices");
  CFStringRef (*property)(CFTypeRef,CFStringRef)=dlsym(RTLD_DEFAULT,"IOHIDServiceClientCopyProperty");
  event=dlsym(RTLD_DEFAULT,"IOHIDServiceClientCopyEvent");
  value=dlsym(RTLD_DEFAULT,"IOHIDEventGetFloatValue");
  if(!create||!match||!list||!property||!event||!value)return ret;
  client=create(kCFAllocatorDefault);
  if(!client)return ret;
  int page=0xff00,usage=5;
  const void *keys[]={CFSTR("PrimaryUsagePage"),CFSTR("PrimaryUsage")};
  const void *vals[]={CFNumberCreate(NULL,kCFNumberIntType,&page),CFNumberCreate(NULL,kCFNumberIntType,&usage)};
  CFDictionaryRef filter=CFDictionaryCreate(NULL,keys,vals,2,&kCFTypeDictionaryKeyCallBacks,&kCFTypeDictionaryValueCallBacks);
  match(client,filter);CFRelease(filter);CFRelease(vals[0]);CFRelease(vals[1]);
  services=list(client);
  if(!services){CFRelease(client);client=NULL;return ret;}
  for(int i=0;i<CFArrayGetCount(services)&&i<256;i++){
   CFStringRef name=property(CFArrayGetValueAtIndex(services,i),CFSTR("Product"));
   if(!name)continue;
   if(CFStringHasPrefix(name,CFSTR("pACC MTR"))||CFStringHasPrefix(name,CFSTR("eACC MTR")))group[i]=1;
   if(CFStringHasPrefix(name,CFSTR("GPU MTR")))group[i]=2;
   CFRelease(name);
  }
 }
 double sum[3]={0},count[3]={0};
 for(int i=0;i<CFArrayGetCount(services)&&i<256;i++){
  if(!group[i])continue;
  CFTypeRef sample=event(CFArrayGetValueAtIndex(services,i),15,0,0);
  if(!sample)continue;
  double temp=value(sample,15<<16);CFRelease(sample);
  if(temp>0 && temp<130){sum[group[i]]+=temp;count[group[i]]++;if(group[i]==1)ret.hot=fmax(ret.hot,temp);}
 }
 if(count[1])ret.cpu=sum[1]/count[1];if(count[2])ret.gpu=sum[2]/count[2];return ret;
}
