/*
 * Knuth-Morris-Pratt (KMP) Substring Pattern Matcher
 * The pattern scalars are decoded once. Each text scalar is held across
 * failure-link transitions, so fallback neither slices nor advances text.
 */

fn kmp_atoms(pattern) {
    let atoms = [];
    for i in 0..pattern.len() { atoms.push(pattern.sub_string(i, 1)); }
    return atoms;
}

fn kmp_lps_atoms(atoms) {
    let m = atoms.len();
    let lps = [];
    for i in 0..m { lps.push(0); }
    let length = 0;
    let i = 1;
    while i < m {
        if atoms[i] == atoms[length] {
            length += 1;
            lps[i] = length;
            i += 1;
        } else if length != 0 {
            length = lps[length - 1];
        } else {
            i += 1;
        }
    }
    return lps;
}

// Compute LPS table for pattern.
fn compute_lps(pattern) {
    return kmp_lps_atoms(kmp_atoms(pattern));
}

// Structural work receipt: scalar reads and actual search comparisons.
// The LPS preprocessing comparisons are separate from search comparisons.
fn kmp_search_with_stats(text, pattern) {
    let matches = [];
    let n = text.len();
    let m = pattern.len();
    let comparisons = 0;
    if m == 0 || n < m {
        return #{ matches: matches, pattern_reads: 0, text_reads: 0, comparisons: 0 };
    }
    let atoms = kmp_atoms(pattern);
    let lps = kmp_lps_atoms(atoms);
    let j = 0;
    for i in 0..n {
        let ch = text.sub_string(i, 1);
        loop {
            comparisons += 1;
            if ch == atoms[j] {
                j += 1;
                if j == m {
                    matches.push(i + 1 - j);
                    j = lps[j - 1];
                }
                break;
            }
            if j == 0 { break; }
            j = lps[j - 1];
        }
    }
    return #{ matches: matches, pattern_reads: m, text_reads: n, comparisons: comparisons };
}

// Search for pattern in text; returns array of scalar match start indices.
fn kmp_search(text, pattern) {
    return kmp_search_with_stats(text, pattern).matches;
}
