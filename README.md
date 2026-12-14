# PRESENT and SIMON Lightweight Block Ciphers in VHDL

VHDL implementations of two lightweight block ciphers designed for constrained hardware such as RFID tags, sensors and IoT devices:

| Core | Block size | Key size | Rounds | Latency |
|---|---|---|---|---|
| `PRESENT_ENCRYPTION` | 64 bits | 80 bits | 31 | 33 clock cycles |
| `PRESENT_DECRYPTION` | 64 bits | 80 bits | 31 | 64 clock cycles |
| `SIMON_ENCRYPTION` | 64 bits | 128 bits | 44 | 46 clock cycles |

All three cores are verified in simulation against the official test vectors from the cipher specifications and against additional vectors from an independent Python reference model.

## Repository structure

```
rtl/
  present/
    PRESENT_ENCRYPTION.vhd    top level, PRESENT-80 encryption
    PRESENT_DECRYPTION.vhd    top level, PRESENT-80 decryption
    Sbox_Func.vhd             4-bit S-box, also used by the key schedule
    PLayer_Func.vhd           64-bit bit permutation
    Inv_Sbox_Func.vhd         inverse S-box
    Inv_PLayer_Func.vhd       inverse bit permutation
  simon/
    SIMON_ENCRYPTION.vhd      top level, SIMON 64/128 encryption
tb/                           self-checking testbenches
scripts/
  run_tests.sh                compile and run all testbenches with GHDL on Linux or macOS
  run_tests.ps1               the same for Windows PowerShell
  reference_model.py          Python models used to generate test vectors
```

## Architecture

Each core is an iterative design that computes one round per clock cycle, controlled by a four-state FSM:

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> LOAD: start = 1
    LOAD --> ROUND
    ROUND --> ROUND: rounds remaining
    ROUND --> DONE: last round
    DONE --> IDLE: start = 0
```

- **IDLE** waits for `start` and loads the input block and key.
- **LOAD** takes one cycle before the rounds begin.
- **ROUND** runs one cipher round and one key-schedule step per cycle.
- **DONE** holds the result on the output until `start` returns to 0.

### PRESENT-80

Each round applies AddRoundKey, a layer of 16 parallel 4-bit S-boxes and the bit permutation `P(i) = 16·i mod 63`, with bit 63 fixed. The key schedule rotates the 80-bit key register left by 61 bits, passes the top nibble through the S-box and XORs the round counter into bits 19 to 15. A final AddRoundKey with K32 produces the ciphertext.

The decryption core first runs the key schedule forward for 31 cycles to collect all round keys, then applies the inverse permutation, the inverse S-boxes and the round keys in reverse order. This is why its latency is about twice that of encryption.

### SIMON 64/128

The 64-bit state is split into two 32-bit words, x and y. Each round computes

```
x' = y ⊕ ((x <<< 1) & (x <<< 8)) ⊕ (x <<< 2) ⊕ k[i]
y' = x
```

The 128-bit key gives the first four round keys. Later round keys are generated with the m = 4 key schedule using the z3 constant sequence.

## Interface

All cores use a rising-edge clock and an asynchronous, active-high reset.

| Port | Direction | PRESENT | SIMON | Description |
|---|---|---|---|---|
| `clk` | in | `std_logic` | `bit` | Clock |
| `RST` | in | `std_logic` | `bit` | Asynchronous reset, active high |
| `start` | in | `std_logic` | `bit` | Hold high to start; bring low to return to IDLE |
| `plain_text` or `cipher_text` | in | 64 bits | 64 bits | Input block |
| `input_key` | in | 80 bits | 128 bits | Key. For SIMON, bits 31 to 0 hold k0. |
| `cipher_text` or `plain_text` | out | 64 bits | 64 bits | Result |

**Usage:** put the block and key on the inputs, then raise `start`. The result appears on the output after the latency in the table above and stays there while `start` is high. Lower `start` to return to IDLE before the next block.

## Verification

Each testbench applies every vector, checks the output, measures the latency and ends with a pass or fail summary:

| Testbench | Official vectors | Reference-model vectors | Result |
|---|---|---|---|
| `tb_present_encryption` | 4, from the PRESENT paper | 8 | All pass |
| `tb_present_decryption` | 4, from the PRESENT paper | 8 | All pass |
| `tb_simon_encryption` | 1, from the SIMON specification | 8 | All pass |

The reference-model vectors are random plaintexts and keys whose expected results come from `scripts/reference_model.py`, an independent Python implementation. The script first checks itself against the official vectors.

### Running the tests

Install [GHDL](https://github.com/ghdl/ghdl), then from the repository root run:

```bash
./scripts/run_tests.sh        # Linux or macOS
.\scripts\run_tests.ps1       # Windows PowerShell
```

Expected output, abbreviated:

```
=== tb_present_encryption ===
Latency: output valid 33 clock cycles after start is sampled
PRESENT_ENCRYPTION: ALL 12 VECTORS PASSED
=== tb_present_decryption ===
Latency: output valid 64 clock cycles after start is sampled
PRESENT_DECRYPTION: ALL 12 VECTORS PASSED
=== tb_simon_encryption ===
Latency: output valid 46 clock cycles after start is sampled
SIMON_ENCRYPTION: ALL 9 VECTORS PASSED
```

The testbenches also work in ModelSim or Questa. Compile all files in `rtl/` and `tb/` as VHDL-2008 and simulate one of the `tb_*` entities.

## Notes and limitations

- There is no separate `done` output. The result is valid while the FSM is in the DONE state.
- The PRESENT cores drive the output to zero outside the DONE state. The SIMON core holds its last result.
- SIMON is implemented for encryption only.
- The PRESENT decryption core and the SIMON core store all round keys in registers. This keeps the logic simple but uses more area than computing round keys on the fly.

## References

- A. Bogdanov et al., "PRESENT: An Ultra-Lightweight Block Cipher," CHES 2007, LNCS 4727, pp. 450–466.
- R. Beaulieu et al., "The SIMON and SPECK Families of Lightweight Block Ciphers," IACR Cryptology ePrint Archive, Report 2013/404.

## License

MIT. See [LICENSE](LICENSE).
