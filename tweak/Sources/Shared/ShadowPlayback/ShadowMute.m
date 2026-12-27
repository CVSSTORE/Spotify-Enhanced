#import "ShadowMute.h"
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>

static NSHashTable *gPlayers;
static NSMutableDictionary *gOrigVolumes;
static __weak AVPlayer *gException;
static BOOL gMuted = NO;
static IMP gOrigSetVolume, gOrigPlay;

static void forceMute(AVPlayer *p) {
    if (!p || p == gException) return;
    if (!gOrigVolumes[p]) gOrigVolumes[p] = @(p.volume);
    ((void(*)(id,SEL,float))gOrigSetVolume)(p, @selector(setVolume:), 0);
}
void SGInstallMuteHooks(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gPlayers = [NSHashTable weakObjectsHashTable];
        gOrigVolumes = [NSMutableDictionary dictionary];

        Method mv = class_getInstanceMethod(AVPlayer.class, @selector(setVolume:));
        gOrigSetVolume = method_getImplementation(mv);
        method_setImplementation(mv, imp_implementationWithBlock(^(AVPlayer *player, float v) {
            [gPlayers addObject:player];
            if (gMuted) forceMute(player);
            else ((void(*)(id,SEL,float))gOrigSetVolume)(player, @selector(setVolume:), v);
        }));

        Method mp = class_getInstanceMethod(AVPlayer.class, @selector(play));
        gOrigPlay = method_getImplementation(mp);
        method_setImplementation(mp, imp_implementationWithBlock(^(AVPlayer *player) {
            [gPlayers addObject:player];
            if (gMuted) forceMute(player);
            ((void(*)(id,SEL))gOrigPlay)(player, @selector(play));
        }));
    });
}
void SGSetMutedExcept(id exception) {
    gMuted = YES; gException = exception;
    for (AVPlayer *p in gPlayers.allObjects) forceMute(p);
}
void SGUnmuteAll(void) {
    gMuted = NO; gException = nil;
    for (AVPlayer *p in gOrigVolumes.allKeys)
        ((void(*)(id,SEL,float))gOrigSetVolume)(p, @selector(setVolume:), [gOrigVolumes[p] floatValue]);
    [gOrigVolumes removeAllObjects];
}
