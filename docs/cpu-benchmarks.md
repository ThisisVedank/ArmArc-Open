# Runtime CPU benchmarks

From the project root, after `./scripts/setup.sh`, run the following commands.

```sh
cd runtime
export BLOOD_CPU=native
../.tools/blood test --release bench.blood
../.tools/blood bench --samples 9 --min-ms 60 --warmup-ms 50
```

These benchmarks use the same decoder, graph builder, interpreter and emitter as the CLI. They construct their inputs in memory and check the fixtures before entering each timing loop. They exclude file loading, external assembly, native execution and GPU rendering. Times measure one entire operation per iteration.

## Workloads

The unrolled series sums the integers 0 through 255 and adds seven for every odd value. Its 4,611 bytes contain 1,282 distinct instructions. Exactly 1,154 execute, producing 33,536. The PE parser benchmark wraps this series in a 5,632-byte PE32+ image with one section and no imports. The test checks the entry point and every copied byte.

The loop sums the integers 1 through 1,024. It has seven static instructions and takes 4,099 steps. The interpreter must return 524,800 at that budget and stop without a result at 4,098. The separate fixture suite in `scripts/test.sh` checks native execution.

## Sample run

Apple M4 Pro, macOS 26.5.1, Blood 0.0.25, native CPU target, -O3, nine samples on December 28, 2026. Other development work was active. Repeat on an idle machine before comparing changes.

| Benchmark | Measured work | Median µs | p95 µs |
| --- | --- | ---: | ---: |
| parse_pe | Parse headers and extract the entry section | 0.1603 | 0.1652 |
| decode_series | Decode all instructions linearly and count them | 11.991 | 12.802 |
| lift_series | Decode reachable bytes, follow branches, sort and validate the graph | 37.317 | 38.131 |
| emit_arm_series | Build assembly text from a precomputed graph | 130.057 | 145.182 |
| interpret_loop | Link branch targets and execute the bounded loop | 14.426 | 14.839 |

The graph builder includes decoding, so adding both times would count decoding twice. Assembly text generation took the most time on this fixture. That result says nothing about game FPS or the speed of the resulting native program.
