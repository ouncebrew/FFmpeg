# FFmpeg-Ounce README

This is a FFMPEG port for Switch 2/Ounce, utilizing viddec.


It can currently decode these formats via the T239's NVDEC:
 - H.264
 - ~H.265~ (supported in HW, not in software)
 - VP8
 - VP9
 - AV1


H.265 and H.266 are supported via software


The lib can also be dynamically linked into your app to avoid the high file size (static link is always available)

## Why not H.265?

TLDR: Licensing


There is actually a *fully implemented* H.265 decoder on S2 in GSV and HW, but the GSV service will reject H.265 streams before it goes through the path (bitmask).


Thus, to get full HW H.265 decode, a bug allowing ARB Read inside GSV1 is nessesary, to get its KProcess handle for patching with kaiHEN's RO


For anyone who wants to pursue this further and find a way via GSV1, GSV1 is just the Tegra multimedia stack (with L1 Widevine in GSV1, it's hinted in PRODINFOF and code, but who knows if keys are there), but with Nintendo TIPC:
 - nvMMLite
 - OMX IL Core
 - NvOS
 - NvMM
 - NvMedia

There is no NvSci (even though this is a orin based chip)


And before you ask - can't you just manually open NVDEC? No. GSV1 holds NVDEC's session, so you must kill GSV1 or use Raw MMIO (neither of which are good ideas)


# FFmpeg README

FFmpeg is a collection of libraries and tools to process multimedia content
such as audio, video, subtitles and related metadata.

## Libraries

* `libavcodec` provides implementation of a wider range of codecs.
* `libavformat` implements streaming protocols, container formats and basic I/O access.
* `libavutil` includes hashers, decompressors and miscellaneous utility functions.
* `libavfilter` provides means to alter decoded audio and video through a directed graph of connected filters.
* `libavdevice` provides an abstraction to access capture and playback devices.
* `libswresample` implements audio mixing and resampling routines.
* `libswscale` implements color conversion and scaling routines.

## Tools

* [ffmpeg](https://ffmpeg.org/ffmpeg.html) is a command line toolbox to
  manipulate, convert and stream multimedia content.
* [ffplay](https://ffmpeg.org/ffplay.html) is a minimalistic multimedia player.
* [ffprobe](https://ffmpeg.org/ffprobe.html) is a simple analysis tool to inspect
  multimedia content.
* Additional small tools such as `aviocat`, `ismindex` and `qt-faststart`.

## Documentation

The offline documentation is available in the **doc/** directory.

The online documentation is available in the main [website](https://ffmpeg.org)
and in the [wiki](https://trac.ffmpeg.org).

### Examples

Coding examples are available in the **doc/examples** directory.

## License

FFmpeg codebase is mainly LGPL-licensed with optional components licensed under
GPL. Please refer to the LICENSE file for detailed information.

## Contributing

Patches should be submitted to [Forgejo](https://code.ffmpeg.org/FFmpeg/FFmpeg/pulls) or the [ffmpeg-devel mailing list](https://lists.ffmpeg.org/mailman3/lists/ffmpeg-devel.ffmpeg.org/) using `git format-patch` or `git send-email`. Github pull requests should be avoided because they are not part of our review process and **will be ignored**.

See [https://ffmpeg.org/developer.html](https://ffmpeg.org/developer.html) for more information.
