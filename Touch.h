#include <stdint.h>
typedef struct { int32_t id; float x,y; } VTPoint;
typedef void (*VTCallback)(int kind, int count, const VTPoint *points, double time);
int VTConnect(VTCallback callback);
void VTDisconnect(void);
