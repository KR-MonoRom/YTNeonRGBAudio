#import "YTRGBRootListController.h"
#import <spawn.h>
#import <rootless.h>

@implementation YTRGBRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (void)killYouTube {
    pid_t pid;
    const char *args[] = {"killall", "-9", "YouTube", NULL};
    posix_spawn(&pid, ROOT_PATH("/usr/bin/killall"), NULL, NULL, (char *const *)args, NULL);
}

@end
