#import "ShadowMute.h"
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>
static NSHashTable *gP; static NSMutableDictionary *gV; static __weak AVPlayer *gEx; static BOOL gM; static IMP gSetV, gPlay;
static void forceM(AVPlayer *p){ if(!p||p==gEx) return; if(!gV[p]) gV[p]=@(p.volume); ((void(*)(id,SEL,float))gSetV)(p,@selector(setVolume:),0); }
void SGInstallMuteHooks(void){ static dispatch_once_t o; dispatch_once(&o,^{
    gP=[NSHashTable weakObjectsHashTable]; gV=[NSMutableDictionary dictionary];
    Method mv=class_getInstanceMethod(AVPlayer.class,@selector(setVolume:)); gSetV=method_getImplementation(mv);
    method_setImplementation(mv, imp_implementationWithBlock(^(AVPlayer *p, float v){ [gP addObject:p]; if(gM) forceM(p); else ((void(*)(id,SEL,float))gSetV)(p,@selector(setVolume:),v); }));
    Method mp=class_getInstanceMethod(AVPlayer.class,@selector(play)); gPlay=method_getImplementation(mp);
    method_setImplementation(mp, imp_implementationWithBlock(^(AVPlayer *p){ [gP addObject:p]; if(gM) forceM(p); ((void(*)(id,SEL))gPlay)(p,@selector(play)); }));
}); }
void SGSetMutedExcept(id e){ gM=YES; gEx=e; for(AVPlayer *p in gP.allObjects) forceM(p); }
void SGUnmuteAll(void){ gM=NO; gEx=nil; for(AVPlayer *p in gV.allKeys) ((void(*)(id,SEL,float))gSetV)(p,@selector(setVolume:),[gV[p] floatValue]); [gV removeAllObjects]; }
