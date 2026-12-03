// PetDFY rootless path shim
// 原 h211 包内 libpetdfyrootless.dylib 仅编译 arm64，arm64e 进程无法加载。
// 本垫片提供 jbroot/rootfs 两个路径映射符号，arm64 + arm64e 双切片。
//
// 符号对照（与原垫片符号表一致）：
//   C++ mangled : __Z6jbrootP8NSString / __Z6rootfsP8NSString
//   C 链接别名  : _jbroot / _rootfs
//
// 语义（按原 arm64 垫片反汇编还原）：
//   rootfs(path)  -> 原样返回 path
//   jbroot(path)   -> 已在 /var/jb 下则原样返回；否则在 /var/jb 前拼前缀

#import <Foundation/Foundation.h>

static NSString *const kJbPrefix = @"/var/jb";

// C++ 链接名: __Z6rootfsP8NSString
NSString *rootfs(NSString *path) {
    return path;
}

// C++ 链接名: __Z6jbrootP8NSString
NSString *jbroot(NSString *path) {
    if (!path) {
        return nil;
    }
    // 已是 rootless 根下路径，不再重复拼接
    if ([path isEqualToString:kJbPrefix] || [path hasPrefix:@"/var/jb/"]) {
        return path;
    }
    if ([path hasPrefix:@"/"]) {
        return [kJbPrefix stringByAppendingFormat:@"/%@", path];
    }
    return [kJbPrefix stringByAppendingString:path];
}

// C 链接别名: _rootfs / _jbroot
extern "C" {
    NSString *_rootfs(NSString *path) {
        return rootfs(path);
    }
    NSString *_jbroot(NSString *path) {
        return jbroot(path);
    }
}
