# Windows DLL and thread test

Compile these two files in the same empty directory. We used MSYS2 MinGW-w64 GCC 13.2.0 Rev5, POSIX thread model, on Windows.

```sh
x86_64-w64-mingw32-gcc -std=c11 -O2 -Wall -Wextra -Werror -m64 -shared -static helper.c -o helper.dll -Wl,--out-implib,libhelper.dll.a
x86_64-w64-mingw32-gcc -std=c11 -O2 -Wall -Wextra -Werror -m64 -static fixture.c libhelper.dll.a -o fixture.exe
./fixture.exe
```

Copy both generated files together to a private test directory on the Mac. With ArmArc and its Wine helper built, run from the repository root with GAME pointing to the full path of fixture.exe.

```sh
bin/armarc-engine inspect "$GAME"
bin/armarc-compat dependencies "$GAME"
bin/armarc-compat run "$GAME"
```

On December 29 the native ArmArc inspector rejected the executable at TLS initialization. The dependency check detected the sibling x64 helper. Wine and Windows both exited 0 and printed identical bytes with CRLF line endings.

```text
main=17,18
worker=17,18
PASS
```

The output SHA-256 was `27aa2a5e786e27286214f1475484245122283b9e6aa945b1a0f35af64e1ad1cd`. The files used for both platforms had these SHA-256 digests. A rebuild can differ due to compiler versions and timestamps.

* fixture.exe `b065703751c924d443fe9db9beef502d0a7976bfb5bf9e0bbc92768c04994f4b`
* helper.dll `740528cfdae69eb0ab07fb3cb2938ee4d4de5faa4b96454b0902932d98d410c2`

Both images had PE TLS directories. GCC emitted emulated TLS for the counter. This proves ordinary sibling DLL loading and the observed per-thread counter behavior. It does not validate a Unity game or guarantee support for PE static TLS variables.
