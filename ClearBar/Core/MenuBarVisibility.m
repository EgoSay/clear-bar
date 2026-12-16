// [INPUT]: 应用白名单和 macOS 27 的可选 MenuBarClientCore 接口。
// [OUTPUT]: 激活结果、取消、超时和退出时的恢复。
// [POS]: 隔离私有 API，接口变化或系统拒绝时保持图标可见。

#import "MenuBarVisibility.h"
#import <dlfcn.h>

// A protocol lets ARC manage the two initializers without hard-linking the
// private classes on older systems. Keep Objective-C exceptions on this side.
@protocol CBConfiguration
- (instancetype)initWithAllowedSystemItems:(NSArray<NSNumber *> *)items
                 allowedBundleIdentifiers:(NSArray<NSString *> *)identifiers;
@end

@protocol CBAssertion
- (void)activateWithConfiguration:(id)configuration completionHandler:(void (^)(NSError *))reply;
- (void)invalidate;
@end

@implementation CBMenuBarVisibility {
    id<CBAssertion> _assertion;
    void (^_pending)(BOOL);
}

+ (BOOL)isSupported {
    static BOOL supported;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        if (!dlopen("/System/Library/PrivateFrameworks/MenuBarClientCore.framework/MenuBarClientCore",
                    RTLD_LAZY | RTLD_LOCAL)) return;
        Class config = NSClassFromString(@"MBAssessmentModeConfiguration");
        Class token = NSClassFromString(@"MBAssessmentModeAssertion");
        supported = [config instancesRespondToSelector:@selector(initWithAllowedSystemItems:allowedBundleIdentifiers:)]
            && [token instancesRespondToSelector:@selector(activateWithConfiguration:completionHandler:)]
            && [token instancesRespondToSelector:@selector(invalidate)];
    });
    return supported;
}

- (void)activateKeeping:(NSArray<NSString *> *)identifiers result:(void (^)(BOOL))result {
    if (![CBMenuBarVisibility isSupported] || !identifiers.count || _assertion) {
        result(NO);
        return;
    }

    _pending = [result copy];
    @try {
        id<CBConfiguration> config = [NSClassFromString(@"MBAssessmentModeConfiguration") alloc];
        // Keep all nine system items supported by this interface on 27.
        config = [config initWithAllowedSystemItems:@[@0, @1, @2, @3, @4, @5, @6, @7, @8]
                        allowedBundleIdentifiers:identifiers];
        _assertion = [NSClassFromString(@"MBAssessmentModeAssertion") new];
        if (!config || !_assertion) {
            [self invalidate];
            return;
        }
        __weak CBMenuBarVisibility *weakSelf = self;
        [_assertion activateWithConfiguration:config completionHandler:^(NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [weakSelf finish:error == nil];
            });
        }];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            [weakSelf finish:NO];
        });
    } @catch (NSException *exception) {
        [self invalidate];
    }
}

- (void)finish:(BOOL)success {
    if (!_pending) return;
    void (^reply)(BOOL) = _pending;
    _pending = nil;
    if (!success) [self releaseRestriction];
    reply(success);
}

- (void)releaseRestriction {
    id<CBAssertion> token = _assertion;
    _assertion = nil;
    @try {
        [token invalidate];
    } @catch (NSException *exception) {
        // A changed system interface must not take down the recovery control.
    }
}

- (void)invalidate {
    if (_pending) [self finish:NO];
    else [self releaseRestriction];
}

- (void)dealloc {
    [self invalidate];
}
@end
