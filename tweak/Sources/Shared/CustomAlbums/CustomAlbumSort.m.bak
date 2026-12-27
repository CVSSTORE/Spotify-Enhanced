#import "CustomAlbumSort.h"
NSInteger SGCustomAlbumSortKey(NSString *d){ if(!d.length) return 0; NSArray<NSString*> *p=[d componentsSeparatedByString:@"-"]; NSInteger y=p.count>0?p[0].integerValue:0, m=p.count>1?p[1].integerValue:0, dd=p.count>2?p[2].integerValue:0; return y*10000+m*100+dd; }
