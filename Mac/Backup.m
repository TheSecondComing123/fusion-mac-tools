// SPDX-License-Identifier: AGPL-3.0-only
#import <Foundation/Foundation.h>

// Only snapshot the game's on-disk progress. Never overwrite an existing backup.
static NSURL *backupRoot(void) {
    NSURL *library = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
                                                         inDomains:NSUserDomainMask].firstObject;
    return [library URLByAppendingPathComponent:@"Fusion Backups" isDirectory:YES];
}

NSString *lastBackup(void) {
    NSArray *names = [NSFileManager.defaultManager contentsOfDirectoryAtPath:backupRoot().path error:nil];
    NSString *name = [[[names filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF BEGINSWITH '20'"]]
                      sortedArrayUsingSelector:@selector(compare:)] lastObject];
    return name ? [@"Latest backup   " stringByAppendingString:[name substringToIndex:MIN(name.length,16)]]
                : @"No manual backups yet";
}

static BOOL snapshot(void) {
    NSFileManager *files = [NSFileManager new];
    NSURL *saves = [files URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
    if (![files fileExistsAtPath:[saves URLByAppendingPathComponent:@"playerData.json"].path]) return NO;
    if (![files createDirectoryAtURL:backupRoot() withIntermediateDirectories:YES attributes:nil error:nil]) return NO;
    NSDateFormatter *formatter = [NSDateFormatter new];
    formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    formatter.dateFormat = @"yyyy-MM-dd HH.mm.ss.SSS";
    NSString *name = [formatter stringFromDate:NSDate.date];
    NSURL *pending = [backupRoot() URLByAppendingPathComponent:[@"." stringByAppendingString:NSUUID.UUID.UUIDString]];
    NSURL *destination = [backupRoot() URLByAppendingPathComponent:name];
    if ([files copyItemAtURL:saves toURL:pending error:nil] &&
        [files contentsEqualAtPath:saves.path andPath:pending.path] &&
        [files moveItemAtURL:pending toURL:destination error:nil]) return YES;
    [files removeItemAtURL:pending error:nil];
    return NO;
}

void backupSaves(void (^done)(BOOL)) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0), ^{
        BOOL success = snapshot();
        dispatch_async(dispatch_get_main_queue(), ^{ done(success); });
    });
}
