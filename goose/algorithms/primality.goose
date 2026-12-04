import std;

const PRIMALITY_U64_MAX: u64 = 18446744073709551615;

fn primality_mul_mod(a_start: u64, b_start: u64, modulus: u64) -> u64 {
    var a = a_start % modulus;
    var b = b_start;
    var result: u64 = 0;
    while b > 0 {
        if b & 1 != 0 {
            if result >= modulus - a { result -= modulus - a; }
            else { result += a; }
        }
        b >>= 1;
        if b > 0 {
            if a >= modulus - a { a -= modulus - a; }
            else { a += a; }
        }
    }
    return result;
}

fn primality_pow_mod(base_start: u64, exponent_start: u64, modulus: u64) -> u64 {
    var base = base_start % modulus;
    var exponent = exponent_start;
    var result: u64 = 1;
    while exponent > 0 {
        if exponent & 1 != 0 { result = primality_mul_mod(result, base, modulus); }
        base = primality_mul_mod(base, base, modulus);
        exponent >>= 1;
    }
    return result;
}

fn primality_gcd(a_start: u64, b_start: u64) -> u64 {
    var a = a_start;
    var b = b_start;
    while b != 0 {
        let remainder = a % b;
        a = b;
        b = remainder;
    }
    return a;
}

// Deterministic Miller–Rabin for every uint64 input using the established seven
// witness bases. Modular multiplication uses add-and-double to avoid overflow.
fn is_prime_u64(n: u64) -> bool {
    if n < 2 { return false; }
    let small_primes: u64[>..] = [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37];
    for prime in small_primes {
        if n == prime { return true; }
        if n % prime == 0 { return false; }
    }
    var d = n - 1;
    var shifts = 0;
    while d & 1 == 0 { d >>= 1; shifts += 1; }
    let bases: u64[>..] = [2, 325, 9375, 28178, 450775, 9785040, 1795265022];
    for base in bases {
        let witness = base % n;
        if witness == 0 { continue; }
        var value = primality_pow_mod(witness, d, n);
        if value == 1 || value == n - 1 { continue; }
        var composite = true;
        var round = 1;
        while round < shifts {
            value = primality_mul_mod(value, value, n);
            if value == n - 1 { composite = false; break; }
            round += 1;
        }
        if composite { return false; }
    }
    return true;
}

fn primality_rho_random(state: u64&) -> u64 {
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}

fn primality_rho_step(value: u64, constant: u64, modulus: u64) -> u64 {
    let square = primality_mul_mod(value, value, modulus);
    if square >= modulus - constant { return square - (modulus - constant); }
    return square + constant;
}

fn primality_pollard_brent(n: u64) -> u64 {
    if n % 2 == 0 { return 2; }
    if n % 3 == 0 { return 3; }
    if n % 5 == 0 { return 5; }
    var state = n ^ 0x9e3779b97f4a7c15;
    if state == 0 { state = 0xd1b54a32d192ed03; }
    let cycle_limit: u64 = 9223372036854775808;
    loop {
        let mut_y = primality_rho_random(state) % (n - 1) + 1;
        let constant = primality_rho_random(state) % (n - 1) + 1;
        var y = mut_y;
        var factor: u64 = 1;
        var cycle_length: u64 = 1;
        var x: u64 = 0;
        var saved_y: u64 = 0;
        while factor == 1 && cycle_length < cycle_limit {
            x = y;
            var step: u64 = 0;
            while step < cycle_length {
                y = primality_rho_step(y, constant, n);
                step += 1;
            }
            var offset: u64 = 0;
            while offset < cycle_length && factor == 1 {
                saved_y = y;
                var batch: u64 = 128;
                if cycle_length - offset < batch { batch = cycle_length - offset; }
                var product: u64 = 1;
                step = 0;
                while step < batch {
                    y = primality_rho_step(y, constant, n);
                    var difference = x - y;
                    if x < y { difference = y - x; }
                    product = primality_mul_mod(product, difference, n);
                    step += 1;
                }
                factor = primality_gcd(product, n);
                offset += batch;
            }
            cycle_length <<= 1;
        }
        if factor == n {
            factor = 1;
            while factor == 1 {
                saved_y = primality_rho_step(saved_y, constant, n);
                var difference = x - saved_y;
                if x < saved_y { difference = saved_y - x; }
                factor = primality_gcd(difference, n);
            }
        }
        if factor > 1 && factor < n { return factor; }
    }
}

// Writes the sorted prime factors with multiplicity. Returns false for zero;
// the result array is unchanged on failure. One has an empty factorization.
fn factorize_u64(n: u64, factors: u64[>..]&) -> bool {
    if n == 0 { return false; }
    var remaining = n;
    var computed: u64[>..] = [];
    let small_primes: u64[>..] = [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37];
    for prime in small_primes {
        while remaining % prime == 0 {
            computed.push(prime);
            remaining /= prime;
        }
    }
    if remaining > 1 {
        var pending: u64[>..] = [remaining];
        while pending.len > 0 {
            let value = pending.pop();
            if value == 1 { continue; }
            if is_prime_u64(value) {
                computed.push(value);
                continue;
            }
            let divisor = primality_pollard_brent(value);
            pending.push(divisor);
            pending.push(value / divisor);
        }
    }
    for index in 1..computed.len {
        var position = index;
        while position > 0 && computed[position] < computed[position - 1] {
            swap(computed[position], computed[position - 1]);
            position -= 1;
        }
    }
    while factors.len > 0 { factors.pop(); }
    for factor in computed { factors.push(factor); }
    return true;
}

fn main() {
    assert(!is_prime_u64(0) && !is_prime_u64(1));
    assert(is_prime_u64(2) && is_prime_u64(3) && is_prime_u64(37));
    assert(is_prime_u64(1000003) && is_prime_u64(PRIMALITY_U64_MAX - 58));
    assert(!is_prime_u64(341550071728321) && !is_prime_u64(3825123056546413051));
    assert(!is_prime_u64(PRIMALITY_U64_MAX));

    var candidate: u64 = 0;
    while candidate <= 5000 {
        var expected = candidate >= 2;
        var divisor: u64 = 2;
        while expected && divisor <= candidate / divisor {
            if candidate % divisor == 0 { expected = false; }
            divisor += 1;
        }
        assert(is_prime_u64(candidate) == expected);
        candidate += 1;
    }

    var factors: u64[>..] = [];
    assert(factorize_u64(1, factors) && factors.len == 0);
    assert(factorize_u64(600851475143, factors));
    assert(factors.len == 4 && factors[0] == 71 && factors[1] == 839 && factors[2] == 1471 && factors[3] == 6857);
    assert(factorize_u64(1000036000099, factors));
    assert(factors.len == 2 && factors[0] == 1000003 && factors[1] == 1000033);
    assert(factorize_u64(9223372036854775808, factors) && factors.len == 63);
    for factor in factors { assert(factor == 2); }
    assert(factorize_u64(PRIMALITY_U64_MAX - 58, factors));
    assert(factors.len == 1 && factors[0] == PRIMALITY_U64_MAX - 58);
    factors.push(17);
    assert(!factorize_u64(0, factors) && factors.len == 2 && factors[1] == 17);
    print("Goose deterministic uint64 Miller–Rabin and Pollard–Brent factorization: ok");
}
