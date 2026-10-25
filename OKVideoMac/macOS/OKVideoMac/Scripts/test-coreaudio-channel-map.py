#!/usr/bin/env python3
"""Exercise the actual patched ChannelMap helper against the AudioUnit contract."""

import pathlib
import subprocess
import sys
import tempfile


def main() -> int:
    if len(sys.argv) != 2:
        print("Usage: test-coreaudio-channel-map.py PATCHED_MPV_SOURCE", file=sys.stderr)
        return 64
    source = (pathlib.Path(sys.argv[1]) / "audio/out/ao_coreaudio.c").read_text()
    start = source.index("static void configure_output_channel_map(")
    cursor = source.index("{", start) + 1
    depth = 1
    while depth:
        depth += (source[cursor] == "{") - (source[cursor] == "}")
        cursor += 1
    helper = source[start:cursor]
    harness = r'''
#include <assert.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
typedef int32_t SInt32;
typedef int32_t OSStatus;
typedef struct { uint32_t mChannelsPerFrame; } AudioStreamBasicDescription;
struct priv { int audio_unit; };
struct ao { struct priv *priv; struct { int num; } channels; };
enum { MP_NUM_CHANNELS=64, kAudioUnitScope_Output=2,
       kAudioUnitProperty_StreamFormat=8, kAudioOutputUnitProperty_ChannelMap=2002 };
static uint32_t device_channels;
static int read_error, write_error, read_calls, write_calls;
static SInt32 captured[64];
static OSStatus AudioUnitGetProperty(int unit, int property, int scope,
    unsigned element, void *value, uint32_t *size) {
    assert(property==kAudioUnitProperty_StreamFormat);
    assert(scope==kAudioUnitScope_Output && element==0);
    assert(*size==sizeof(AudioStreamBasicDescription));
    read_calls++;
    if (read_error) return -50;
    ((AudioStreamBasicDescription *)value)->mChannelsPerFrame=device_channels;
    return 0;
}
static OSStatus AudioUnitSetProperty(int unit, int property, int scope,
    unsigned element, const void *value, uint32_t size) {
    assert(property==kAudioOutputUnitProperty_ChannelMap);
    assert(scope==kAudioUnitScope_Output && element==0);
    assert(size==device_channels*sizeof(SInt32));
    assert(device_channels<=64);
    memcpy(captured,value,size);
    write_calls++;
    return write_error ? -50 : 0;
}
#define CHECK_CA_WARN(message) (err==0)
#define MP_WARN(...) ((void)0)
#define MP_VERBOSE(...) ((void)0)
#define talloc_array(ctx,type,count) ((type *)malloc(sizeof(type)*(count)))
#define talloc_free(value) free(value)
'''
    cases = r'''
static void check_case(int input, uint32_t output, int get_failure, int set_failure) {
    struct priv state={0}; struct ao ao={.priv=&state,.channels={.num=input}};
    device_channels=output;read_error=get_failure;write_error=set_failure;
    read_calls=write_calls=0;memset(captured,0x7f,sizeof(captured));
    configure_output_channel_map(&ao);
    if (input==1) { assert(read_calls==0 && write_calls==0); return; }
    assert(read_calls==1);
    if (get_failure || !output || output>64) { assert(write_calls==0); return; }
    assert(write_calls==1);
    for (uint32_t i=0;i<output;i++)
        assert(captured[i]==(i<(uint32_t)input ? (SInt32)i : -1));
}
int main(void) {
    check_case(1,2,0,0);       // Preserve AudioUnit's default mono remix.
    check_case(2,2,0,0);
    check_case(6,8,0,0);
    check_case(8,6,0,0);
    check_case(2,0,0,0);
    check_case(2,65,0,0);
    check_case(2,2,1,0);
    check_case(2,2,0,1);       // Optional mapping failure must return safely.
    puts("CoreAudio ChannelMap contract: 8 cases passed (ASan/UBSan)");
}
'''
    with tempfile.TemporaryDirectory(prefix="macbox-channel-map-") as directory:
        root = pathlib.Path(directory)
        code = root / "contract.c"
        binary = root / "contract"
        code.write_text(harness + helper + cases)
        subprocess.run(
            ["/usr/bin/xcrun", "clang", "-g", "-fsanitize=address,undefined",
             str(code), "-o", str(binary)], check=True
        )
        subprocess.run([str(binary)], check=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
