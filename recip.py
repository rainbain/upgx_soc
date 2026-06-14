def cl0(v):
    return v & 0xFFFFFFFF

def cl1(v):
    return v & 0x1FFFFFFFF

def recip(denominator):
    remainder = 2 << 16
    quotient = 0

    for i in range(16):
        if remainder >= denominator:
            remainder = cl1(remainder - denominator)
            quotient = cl0((quotient << 1) | 1)
        else:
            quotient = cl0(quotient << 1)
        
        remainder = cl1(remainder << 1)


    
    return quotient

def test(value):
    expected = int((1.0 / (value / 2**16)) * (2**32))
    actual = recip(value)

    print(f"Expected {hex(expected)}, got {hex(actual)}, {float(actual) / (2**32)}")

test(0x00010000)