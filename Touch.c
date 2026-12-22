#include "Touch.h"
#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdatomic.h>
#include <time.h>

// Keep the private driver ABI behind this adapter. Reject unknown devices.
typedef const void *Device;
typedef struct {
    int32_t frame;
    double timestamp;
    int32_t path, state, identity, hand;
    float x, y, vx, vy;
    uint8_t remainder[48];
} Contact;
_Static_assert(sizeof(Contact)==96 && offsetof(Contact,x)==32, "unexpected touch ABI");
typedef void (*Frame)(Device,const Contact *,size_t,double,size_t);
static CFArrayRef (*list)(void);
static void (*start)(Device,int), (*stop)(Device);
static void (*attach)(Device,Frame), (*detach)(Device,Frame);
static bool (*internal)(Device), (*running)(Device);
static int (*family)(Device,int *);
static int (*identifier)(Device,uint64_t *);
static CFArrayRef devices;
static _Atomic(Device) selected[2];
static _Atomic(VTCallback) handler;
static void *lib;

static void receive(Device d,const Contact *raw,size_t n,double time,size_t frame) {
    VTCallback cb=atomic_load(&handler);
    int kind=d==atomic_load(&selected[0])?0:(d==atomic_load(&selected[1])?1:-1);
    if (!cb || kind<0 || n>32 || (n && !raw)) return;
    VTPoint p[10]; int used=0;
    for (size_t i=0;i<n && used<10;i++) {
        const Contact *c=&raw[i];
        if (c->state!=3 && c->state!=4) continue;
        if (!isfinite(c->x) || !isfinite(c->y) || c->x<-.1 || c->y<-.1 || c->x>1.1 || c->y>1.1) return;
        p[used++]=(VTPoint){c->path,c->x,c->y};
    }
    cb(kind,used,p,clock_gettime_nsec_np(CLOCK_UPTIME_RAW)*1e-9);
}
void VTDisconnect(void) {
    atomic_store(&handler,NULL);
    for (int i=0;i<2;i++) {
        Device d=atomic_exchange(&selected[i],NULL);
        if (d) { detach(d,receive); stop(d); }
    }
    if (devices) { CFRelease(devices); devices=NULL; }
}
int VTConnect(VTCallback callback) {
    VTDisconnect();
    if (!lib) lib=dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",RTLD_LOCAL|RTLD_LAZY);
    if (!lib) return -1;
    list=dlsym(lib,"MTDeviceCreateList");
    attach=dlsym(lib,"MTRegisterContactFrameCallback");
    detach=dlsym(lib,"MTUnregisterContactFrameCallback");
    start=dlsym(lib,"MTDeviceStart"); stop=dlsym(lib,"MTDeviceStop");
    internal=dlsym(lib,"MTDeviceIsBuiltIn"); running=dlsym(lib,"MTDeviceIsRunning");
    family=dlsym(lib,"MTDeviceGetFamilyID"); identifier=dlsym(lib,"MTDeviceGetDeviceID");
    if (!list || !start || !stop || !attach || !detach || !internal || (!family && !identifier)) return -1;
    devices=list();
    if (!devices) return 0;
    int result=0;
    for (CFIndex i=0;i<CFArrayGetCount(devices);i++) {
        Device d=CFArrayGetValueAtIndex(devices,i);
        int f=0; uint64_t id=0;
        if (family) family(d,&f);
        if (identifier) identifier(d,&id);
        int kind=(f==112 || f==113 || (id>>56)==4) ? 1 :
                 (internal(d) && ((id>>56)==7 || f==109 || id==0) ? 0 : -1);
        if (kind<0 || atomic_load(&selected[kind])) continue;
        atomic_store(&selected[kind],d);
        attach(d,receive);
        start(d,0);
        if (running && !running(d)) {
            atomic_store(&selected[kind],NULL); detach(d,receive); stop(d);
        } else result |= (1<<kind);
    }
    atomic_store(&handler,callback);
    return result;
}
