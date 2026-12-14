"""Python reference models for PRESENT-80 and SIMON 64/128.

Used to generate the "reference model" test vectors in tb/.
Run:  python scripts/reference_model.py
"""
import random

PRESENT_SBOX = [0xC, 0x5, 0x6, 0xB, 0x9, 0x0, 0xA, 0xD, 0x3, 0xE, 0xF, 0x8, 0x4, 0x7, 0x1, 0x2]


def present80_encrypt(plaintext, key):
    def sbox_layer(state):
        return sum(PRESENT_SBOX[(state >> (4 * i)) & 0xF] << (4 * i) for i in range(16))

    def p_layer(state):
        out = 0
        for i in range(64):
            if (state >> i) & 1:
                out |= 1 << (63 if i == 63 else (16 * i) % 63)
        return out

    state = plaintext
    for round_counter in range(1, 32):
        state ^= key >> 16
        state = p_layer(sbox_layer(state))
        key = ((key << 61) | (key >> 19)) & ((1 << 80) - 1)
        key = (PRESENT_SBOX[key >> 76] << 76) | (key & ((1 << 76) - 1))
        key ^= round_counter << 15
    return state ^ (key >> 16)


def simon64_128_encrypt(plaintext, key):
    mask = 0xFFFFFFFF
    rol = lambda x, n: ((x << n) | (x >> (32 - n))) & mask
    ror = lambda x, n: ((x >> n) | (x << (32 - n))) & mask
    z3 = "11011011101011000110010111100000010010001010011100110100001111"

    k = [(key >> (32 * i)) & mask for i in range(4)]
    for i in range(4, 44):
        tmp = ror(k[i - 1], 3) ^ k[i - 3]
        tmp ^= ror(tmp, 1)
        k.append((~k[i - 4] & mask) ^ tmp ^ int(z3[(i - 4) % 62]) ^ 3)

    x, y = plaintext >> 32, plaintext & mask
    for i in range(44):
        x, y = y ^ (rol(x, 1) & rol(x, 8)) ^ rol(x, 2) ^ k[i], x
    return (x << 32) | y


if __name__ == "__main__":
    # Official test vectors
    assert present80_encrypt(0, 0) == 0x5579C1387B228445
    assert present80_encrypt(0, (1 << 80) - 1) == 0xE72C46C0F5945049
    assert present80_encrypt((1 << 64) - 1, 0) == 0xA112FFC72F68417B
    assert present80_encrypt((1 << 64) - 1, (1 << 80) - 1) == 0x3333DCD3213210D2
    assert simon64_128_encrypt(0x656B696C20646E75,
                               0x1B1A1918131211100B0A090803020100) == 0x44C8FC20B9DFA07A
    print("Reference models match the official test vectors.\n")

    random.seed(2026)  # same seed as the vectors in tb/
    print("PRESENT-80 (plaintext, key -> ciphertext)")
    for _ in range(8):
        p, k = random.getrandbits(64), random.getrandbits(80)
        print(f"  {p:016X}  {k:020X}  ->  {present80_encrypt(p, k):016X}")
    print("\nSIMON 64/128 (plaintext, key -> ciphertext)")
    for _ in range(8):
        p, k = random.getrandbits(64), random.getrandbits(128)
        print(f"  {p:016X}  {k:032X}  ->  {simon64_128_encrypt(p, k):016X}")
