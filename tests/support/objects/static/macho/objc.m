// An Objective-C class of its own root, which only the runtime of an image that dyld loads can register.
__attribute__((objc_root_class)) @interface Counted
+ (int)answer;
@end

@implementation Counted
+ (int)answer {
    return 42;
}
@end

int objc_answer(void) { return [Counted answer]; }
