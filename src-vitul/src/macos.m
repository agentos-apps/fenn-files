#import <AppKit/AppKit.h>
#include <stdbool.h>
#include <string.h>
#include <sys/mount.h>

bool fenn_volume_is_browsable(const char *path) {
    struct statfs volume;
    return statfs(path, &volume) == 0 && !(volume.f_flags & MNT_DONTBROWSE);
}

bool fenn_open_nearby_device_picker(const char *urlString) {
    @autoreleasepool {
        NSURL *url = [NSURL URLWithString:[NSString stringWithUTF8String:urlString]];
        if (!url) return false;
        NSWorkspace *workspace = NSWorkspace.sharedWorkspace;
        // A running AgentOS may be a different build from the registered URL handler.
        NSRunningApplication *running = nil;
        for (NSRunningApplication *app in [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.litevar.agentos.desktop.agentosDesktop"]) {
            if (app.terminated || !app.bundleURL) continue;
            if (app.active) {
                running = app;
                break;
            }
            if (!running || [app.launchDate compare:running.launchDate] == NSOrderedDescending) running = app;
        }
        NSURL *target = running.bundleURL ?: [workspace URLForApplicationToOpenURL:url];
        if (!target) return false;

        if (@available(macOS 10.15, *)) {
            NSWorkspaceOpenConfiguration *configuration = [NSWorkspaceOpenConfiguration configuration];
            configuration.allowsRunningApplicationSubstitution = NO;
            dispatch_semaphore_t finished = dispatch_semaphore_create(0);
            __block bool opened = false;
            [workspace openURLs:@[url] withApplicationAtURL:target configuration:configuration
              completionHandler:^(NSRunningApplication *app, NSError *error) {
                opened = app != nil && error == nil;
                dispatch_semaphore_signal(finished);
            }];
            // The command runs on the Rust blocking pool. AppKit replies on a concurrent queue.
            dispatch_semaphore_wait(finished, DISPATCH_TIME_FOREVER);
            return opened;
        }
        return [workspace openURLs:@[url] withApplicationAtURL:target options:NSWorkspaceLaunchDefault
                    configuration:@{} error:NULL] != nil;
    }
}

char *fenn_applications(const char *path) {
    @autoreleasepool {
        NSURL *file = [NSURL fileURLWithPath:[NSString stringWithUTF8String:path]];
        NSWorkspace *workspace = NSWorkspace.sharedWorkspace;
        NSURL *preferred = [workspace URLForApplicationToOpenURL:file];
        NSMutableArray *rows = [NSMutableArray array];
        NSArray<NSURL *> *candidates = preferred ? @[preferred] : @[];
        if (@available(macOS 12.0, *)) candidates = [workspace URLsForApplicationsToOpenURL:file];
        for (NSURL *url in candidates) {
            NSString *name = [[NSFileManager defaultManager] displayNameAtPath:url.path];
            [rows addObject:@{@"path":url.path, @"name":name.stringByDeletingPathExtension, @"isDefault":@([url isEqual:preferred])}];
        }
        NSData *data = [NSJSONSerialization dataWithJSONObject:rows options:0 error:NULL];
        NSString *json = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        return strdup(json.UTF8String ?: "[]");
    }
}
