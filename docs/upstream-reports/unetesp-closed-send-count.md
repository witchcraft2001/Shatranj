# UNETESP: SEND on a closed channel returns a nonzero byte count

## Observed result

A one-byte SEND on a closed channel returns `A=11` (`NERR_STATE`). DE is
0x9000 on both channels. No bytes were submitted to TCP. A caller using the
reported progress for bookkeeping can therefore advance past unsent data.

The returned value equals the caller’s buffer address. The closed-channel check completes without sending an AT command.

The same test returned DE=0x9000 on both channels in a local 0.3.3 binary
(SHA-256 `6db976510112a312f4aa983dc4e1e0008050d8d43bff727ba3159e387c85ed87`).

## Reproduction

Tested the unmodified UNETESP 0.3.1 L1 image under z88dk-ticks. Its
SHA-256 is `2f68f7a1b6cfa1667465944fbf970062426f7affddeb42ae9ac4d1a236a20ed7`. The library image was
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
