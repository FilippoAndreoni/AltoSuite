#include <string.h>
static inline int wanted(const char *s, size_t n, int claude){
 return claude ? (memmem(s,n,"\"type\":\"assistant\"",18)!=NULL && memmem(s,n,"\"usage\":",8)!=NULL) : memmem(s,n,"\"type\":\"token_count\"",20)!=NULL;
}
