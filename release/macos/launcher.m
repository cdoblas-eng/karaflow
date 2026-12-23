// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

#import <Foundation/Foundation.h>
#include <unistd.h>

int main(int argc, char **argv) {
    @autoreleasepool {
        NSString *script = [NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"karaflow.py"];
        char *args[argc + 4];
        args[0] = "/usr/bin/python3";
        args[1] = "-Bu";
        args[2] = (char *)script.fileSystemRepresentation;
        args[3] = "--no-browser";
        for (int i = 1; i < argc; i++) {
            args[i + 3] = argv[i];
        }
        args[argc + 3] = NULL;
        execv(args[0], args);
        perror("KaraFlow: python3");
        return 1;
    }
}
