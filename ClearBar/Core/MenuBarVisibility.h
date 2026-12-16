// [INPUT]: 当前要保留的应用标识符。
// [OUTPUT]: 可随时释放的 macOS 菜单栏临时显示规则。
// [POS]: Swift 和可选的 MenuBarClientCore 之间的唯一接口。

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface CBMenuBarVisibility : NSObject
+ (BOOL)isSupported;
- (void)activateKeeping:(NSArray<NSString *> *)identifiers
                 result:(void (^)(BOOL success))result NS_SWIFT_NAME(activate(keeping:result:));
- (void)invalidate;
@end

NS_ASSUME_NONNULL_END
