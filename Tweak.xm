#import <UIKit/UIKit.h>
#import <substrate.h>
#import <mach-o/dyld.h>

#define UI_IMAGE       "UnityFramework"
#define OFFSET_HOOK    0x00000000
#define LINE_MULT      3.0f

static uintptr_t g_base = 0;

static uintptr_t find_image(const char *name) {
    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        const char *n = _dyld_get_image_name(i);
        if (n && strstr(n, name))
            return (uintptr_t)_dyld_get_image_header(i);
    }
    return 0;
}

static float (*orig_hook)(float);
static float new_hook(float v) { return orig_hook(v) * LINE_MULT; }

static CAShapeLayer *g_line_layer = nil;
static CGPoint g_start;
static BOOL g_dragging = NO;

static void install_overlay(UIWindow *win) {
    if (g_line_layer) return;
    g_line_layer = [CAShapeLayer layer];
    g_line_layer.frame = win.bounds;
    g_line_layer.fillColor = [UIColor clearColor].CGColor;
    g_line_layer.strokeColor = [UIColor cyanColor].CGColor;
    g_line_layer.lineWidth = 2.0;
    g_line_layer.lineCap = kCALineCapRound;
    [win.layer addSublayer:g_line_layer];
}

static void (*orig_sendEvent)(UIWindow *, SEL, UIEvent *);
static void new_sendEvent(UIWindow *self, SEL _cmd, UIEvent *e) {
    orig_sendEvent(self, _cmd, e);
    if (e.type != UIEventTypeTouches) return;
    install_overlay(self);
    for (UITouch *t in e.allTouches) {
        CGPoint p = [t locationInWindow:self];
        switch (t.phase) {
            case UITouchPhaseBegan:
                g_start = p; g_dragging = YES;
                break;
            case UITouchPhaseMoved: {
                if (!g_dragging) break;
                CGFloat dx = p.x - g_start.x, dy = p.y - g_start.y;
                CGFloat len = MAX(hypot(dx, dy), 1.0);
                CGPoint end = CGPointMake(g_start.x + dx / len * 600.0 * LINE_MULT,
                                          g_start.y + dy / len * 600.0 * LINE_MULT);
                UIBezierPath *path = [UIBezierPath bezierPath];
                [path moveToPoint:g_start];
                [path addLineToPoint:end];
                g_line_layer.path = path.CGPath;
                break;
            }
            case UITouchPhaseEnded:
            case UITouchPhaseCancelled:
                g_line_layer.path = NULL;
                g_dragging = NO;
                break;
            default: break;
        }
    }
}

%ctor {
    g_base = find_image(UI_IMAGE);
    if (g_base) {
        void *fn = (void *)(g_base + OFFSET_HOOK);
        if (fn) {
            MSHookFunction(fn, (void *)new_hook, (void **)&orig_hook);
        }
    }
    Class winCls = objc_getClass("UIWindow");
    if (winCls) {
        Method m = class_getInstanceMethod(winCls, @selector(sendEvent:));
        if (m) {
            MSHookMessageEx(winCls, @selector(sendEvent:),
                            (IMP)new_sendEvent, (IMP *)&orig_sendEvent);
        }
    }
}
