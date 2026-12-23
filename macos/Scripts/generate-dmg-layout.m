#import <Foundation/Foundation.h>
#import <CoreServices/CoreServices.h>

// Finder 的 icvp.backgroundImageAlias 需要 AliasRecord，不是 NSURL bookmark。
static NSData *backgroundAlias(NSString *path) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    AliasHandle alias = NULL;
    OSStatus status = FSNewAliasFromPath(NULL, path.fileSystemRepresentation, 0, &alias, NULL);
    NSData *data = nil;
    if (status == noErr && alias) {
        data = [NSData dataWithBytes:*alias length:GetAliasSize(alias)];
    }
    if (alias) DisposeHandle((Handle)alias);
#pragma clang diagnostic pop
    if (!data.length) {
        fprintf(stderr, "Cannot create DMG background alias: %s (%d)\n", path.UTF8String, (int)status);
        exit(1);
    }
    return data;
}

static void append32(NSMutableData *data, uint32_t value) {
    uint32_t bigEndian = htonl(value);
    [data appendBytes:&bigEndian length:sizeof(bigEndian)];
}

static NSData *plist(NSDictionary *options) {
    NSError *error = nil;
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:options
        format:NSPropertyListBinaryFormat_v1_0 options:0 error:&error];
    if (!data) {
        fprintf(stderr, "Cannot encode DMG layout: %s\n", error.localizedDescription.UTF8String);
        exit(1);
    }
    return data;
}

static NSData *record(NSString *name, const char *keyAndType, NSData *value) {
    NSMutableData *entry = [NSMutableData data];
    append32(entry, (uint32_t)name.length); // UTF-16 码元数
    [entry appendData:[name dataUsingEncoding:NSUTF16BigEndianStringEncoding]];
    [entry appendBytes:keyAndType length:8];
    if (memcmp(keyAndType + 4, "blob", 4) == 0) append32(entry, (uint32_t)value.length);
    [entry appendData:value];
    return entry;
}

static NSData *iconPosition(uint32_t x, uint32_t y) {
    NSMutableData *position = [NSMutableData data];
    append32(position, x);
    append32(position, y);
    append32(position, 0xffffffff);
    append32(position, 0xffff0000);
    return position;
}

// 只为只读镜像生成一个叶节点，不需要实现完整的 .DS_Store 分配器。
// Bud1 的偏移从文件第 4 字节算起，块地址的低 5 位是 log2(块大小)。
static NSData *makeStore(NSArray<NSData *> *entries) {
    const uint32_t superBlock = 32, directory = 2048, page = 4096, pageSize = 4096;
    NSMutableData *data = [NSMutableData data];
    append32(data, 1);
    [data appendBytes:"Bud1" length:4];
    append32(data, directory);
    append32(data, 2048);
    append32(data, directory);

    // DSDB：根节点编号、树深、记录数、节点数、页大小。
    data.length = 4 + superBlock;
    append32(data, 2);
    append32(data, 0);
    append32(data, (uint32_t)entries.count);
    append32(data, 1);
    append32(data, pageSize);

    data.length = 4 + directory;
    append32(data, 3);
    append32(data, 0);
    append32(data, directory | 11);
    append32(data, superBlock | 5);
    append32(data, page | 12);
    data.length += (256 - 3) * 4; // 块表按 256 项对齐
    append32(data, 1);
    [data appendBytes:"\x04" "DSDB" length:5];
    append32(data, 1);
    // 前两个 32 字节块、目录和叶节点已占用，其余伙伴块空闲。
    for (unsigned width = 0; width < 32; ++width) {
        BOOL available = (width >= 6 && width <= 10) || (width >= 13 && width <= 30);
        append32(data, available ? 1 : 0);
        if (available) append32(data, 1u << width);
    }

    data.length = 4 + page;
    append32(data, 0);
    append32(data, (uint32_t)entries.count);
    for (NSData *entry in entries) [data appendData:entry];
    if (data.length > 4 + page + pageSize) {
        fprintf(stderr, "DMG layout exceeds one .DS_Store page.\n");
        exit(1);
    }
    data.length = 4 + page + pageSize;
    return data;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc != 13) {
            fprintf(stderr, "Usage: %s volume app readme command x y width height left right top bottom\n", argv[0]);
            return 2;
        }
        NSString *volume = @(argv[1]);
        NSString *image = [volume stringByAppendingPathComponent:@".background/dmg-background.png"];
        NSString *bounds = [NSString stringWithFormat:@"{{%s, %s}, {%s, %s}}", argv[5], argv[6], argv[7], argv[8]];
        NSData *window = plist(@{
            @"WindowBounds": bounds, @"ShowStatusBar": @YES, @"ShowToolbar": @NO,
            @"ShowSidebar": @NO, @"ContainerShowSidebar": @NO, @"SidebarWidth": @0,
            @"ShowTabView": @NO, @"ShowPathbar": @NO, @"PreviewPaneVisibility": @NO
        });
        NSData *icons = plist(@{
            @"viewOptionsVersion": @1, @"arrangeBy": @"none", @"labelOnBottom": @YES,
            @"backgroundType": @2, @"backgroundImageAlias": backgroundAlias(image),
            // 即使使用图片背景，缺少 RGB 三项也会让 Finder 忽略整个 icvp（包括图标大小）。
            @"backgroundColorRed": @1.0, @"backgroundColorGreen": @1.0, @"backgroundColorBlue": @1.0,
            @"iconSize": @96.0, @"textSize": @12.0, @"gridSpacing": @100.0,
            @"gridOffsetX": @0.0, @"gridOffsetY": @0.0, @"showIconPreview": @YES,
            @"showItemInfo": @NO, @"scrollPositionX": @0.0, @"scrollPositionY": @0.0
        });
        uint32_t left = atoi(argv[9]), right = atoi(argv[10]);
        uint32_t top = atoi(argv[11]), bottom = atoi(argv[12]);
        NSDictionary *positions = @{
            @(argv[2]): iconPosition(left, top), @"Applications": iconPosition(right, top),
            @(argv[3]): iconPosition(left, bottom), @(argv[4]): iconPosition(right, bottom)
        };
        // B 树记录按文件名（不区分大小写）、四字节键排序。
        NSMutableArray *entries = [NSMutableArray arrayWithArray:@[
            record(@".", "bwspblob", window),
            record(@".", "icvltype", [NSData dataWithBytes:"icnv" length:4]),
            record(@".", "icvpblob", icons),
            record(@".", "vSrnlong", [NSData dataWithBytes:"\0\0\0\1" length:4])
        ]];
        for (NSString *name in [positions.allKeys sortedArrayUsingSelector:@selector(caseInsensitiveCompare:)]) {
            [entries addObject:record(name, "Ilocblob", positions[name])];
        }
        NSString *store = [volume stringByAppendingPathComponent:@".DS_Store"];
        NSError *error = nil;
        if (![makeStore(entries) writeToFile:store options:NSDataWritingAtomic error:&error]) {
            fprintf(stderr, "Cannot write DMG layout: %s\n", error.localizedDescription.UTF8String);
            return 1;
        }
        return 0;
    }
}
