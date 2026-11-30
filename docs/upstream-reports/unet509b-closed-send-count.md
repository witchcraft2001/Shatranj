# UNET509B: SEND on a closed channel returns a nonzero byte count

## Observed result

A one-byte SEND on a closed channel returns `A=11` (`NERR_STATE`). DE is
0 on channel 0, 1 on channel 1. No bytes were submitted to TCP. A caller using the
reported progress for bookkeeping can therefore advance past unsent data.

In the 0.1.2 source, `F_SEND` calls `CH_STATE_PTR`, which loads the channel number into DE. The closed-state branch then returns through `RET_STATE`. The diagnostic routine preserves that DE value. The same test on a local 0.1.4 binary produced the same two results (SHA-256 `a7e26ccbf26f0c389960a175b10c4f49ee5ca0eeead265412871ceafa77a8b8f`).

## Reproduction

Tested the unmodified UNET509B 0.1.2 L1 image under z88dk-ticks. Its
SHA-256 is `4f9d5d736f52dadeddba28db8a71f6c6e253f49da646bf17cb4b67a78b51ccb1`. The library image was
relocated to WIN1 (0x4000), with the channel slots in their initial closed
state. The test exercises the public function 6 entry on the Z80 without
a NIC, broker or peer.

1. Keep channel 1 closed and put a single payload byte in a caller-owned buffer at 0x9000.
2. Call SEND with A=1, DE=0x9000 and IX=1, then record A and DE immediately.
3. Repeat on channel 0 to compare both result paths.

## Requested change

Return `NERR_STATE` with `DE=0` on this pre-transmission rejection.
Keep the actual progress on errors after transmission has begun. Add the
two closed-channel calls above to the backend tests. If DE is intentionally
unspecified for this status, document that exception in the shared SEND ABI
so callers can distinguish it from a valid progress result.
