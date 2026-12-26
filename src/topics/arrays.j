# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.29.0

# jsonschema - keywords on arrays: `prefixItems`, `items`, `contains` with its bounds,
# `minItems`, `maxItems`, `uniqueItems` and `unevaluatedItems`.
# Spliced into jsonschema.j via include - not a standalone module.

/**
 * Apply one array keyword. Keywords this topic does not own pass.
 *
 * @param s {Schema} the compiled schema
 * @param node {json.Value} the schema object
 * @param here {Here} its position
 * @param inst {json.Value} the value, an array
 * @param k {string} the keyword
 * @return {Outcome} the keyword's outcome
 */
func arrayKeyword(s as Schema, node as json.Value, here as Here, inst as json.Value, k as string) {
    def n as int init json.length($inst);
    match ($k) {
        when "prefixItems" { return prefixItems($s, $node, $here, $inst); }
        when "items" { return itemsKeyword($s, $node, $here, $inst); }
        when "contains" { return containsKeyword($s, $node, $here, $inst); }
        when "uniqueItems" { return uniqueItems($node, $here, $inst); }
        when "minItems" {
            if ($n < count($node, $here, $k)) {
                return fail(
                    $here,
                    $k,
                    "must have at least " + limitText($node, "minItems") + " items");
            }
        }
        when "maxItems" {
            if ($n > count($node, $here, $k)) {
                return fail(
                    $here,
                    $k,
                    "must have at most " + limitText($node, "maxItems") + " items");
            }
        }
        else {
        }
    }
    return pass();
}

/**
 * Evaluate one item against a subschema.
 *
 * The item's own annotations describe the item, not the array, so a passing
 * outcome comes back without them; the caller annotates the index.
 *
 * @param s {Schema} the compiled schema
 * @param sub {json.Value} the subschema
 * @param here {Here} the array's position
 * @param step {string} the escaped pointer from the schema object to `sub`
 * @param inst {json.Value} the array
 * @param i {int} the item's index
 * @return {Outcome} the item's outcome, without annotations
 */
func item(
    s as Schema,
    sub as json.Value,
    here as Here,
    step as string,
    inst as json.Value,
    i as int) {
    def at as string init "/" + convert.toString($i);
    def o as Outcome init evaluate(
        $s,
        $sub,
        into($s, $here, $sub, $step, $at),
        json.get($inst, $at));
    if ($o.valid) {
        return pass();
    }
    return $o;
}

/**
 * `prefixItems`: item i must pass subschema i, for as many as both have.
 *
 * @param s {Schema} the compiled schema
 * @param node {json.Value} the schema object
 * @param here {Here} its position
 * @param inst {json.Value} the array
 * @return {Outcome} the outcome, annotating the leading items it evaluated
 */
func prefixItems(s as Schema, node as json.Value, here as Here, inst as json.Value) {
    def n as int init math.min(branchCount($node, $here, "prefixItems"), json.length($inst));
    def acc as Outcome init pass();
    for (def i in 0..$n) {
        def step as string init "/prefixItems/" + convert.toString($i);
        $acc = merge($acc, item($s, json.get($node, $step), $here, $step, $inst, $i));
        if ($here.fast and not $acc.valid) {
            return $acc;
        }
    }
    $acc.items = $n;
    return $acc;
}

/**
 * `items`: every item after those `prefixItems` covers must pass.
 *
 * @param s {Schema} the compiled schema
 * @param node {json.Value} the schema object
 * @param here {Here} its position
 * @param inst {json.Value} the array
 * @return {Outcome} the outcome, annotating every item
 */
func itemsKeyword(s as Schema, node as json.Value, here as Here, inst as json.Value) {
    def from as int init 0;
    if (kindAt($node, "/prefixItems") == "list") {
        $from = json.length($node, "/prefixItems");
    }
    def sub as json.Value init json.get($node, "/items");
    def acc as Outcome init pass();
    def n as int init json.length($inst);
    if ($from > $n) {
        $from = $n;
    }
    for (def i in $from..$n) {
        $acc = merge($acc, item($s, $sub, $here, "/items", $inst, $i));
        if ($here.fast and not $acc.valid) {
            return $acc;
        }
    }
    $acc.items = json.length($inst);
    return $acc;
}

/**
 * `contains`, bounded by `minContains` (default 1) and `maxContains`.
 *
 * @param s {Schema} the compiled schema
 * @param node {json.Value} the schema object
 * @param here {Here} its position
 * @param inst {json.Value} the array
 * @return {Outcome} the outcome, annotating the items that matched
 */
func containsKeyword(s as Schema, node as json.Value, here as Here, inst as json.Value) {
    def sub as json.Value init json.get($node, "/contains");
    def probe as Here init $here;
    $probe.fast = true;
    def hits as map of string to bool init {};
    for (def i in 0..json.length($inst)) {
        if (item($s, $sub, $probe, "/contains", $inst, $i).valid) {
            $hits[convert.toString($i)] = true;
        }
    }
    def least as int init 1;
    if (json.has($node, "/minContains")) {
        $least = count($node, $here, "minContains");
    }
    if (len($hits) < $least) {
        if (json.has($node, "/minContains")) {
            return fail(
                $here,
                "minContains",
                "must contain at least " + convert.toString($least) + " matching items");
        }
        return fail($here, "contains", "contains no item matching the schema");
    }
    if (json.has($node, "/maxContains") and len($hits) > count($node, $here, "maxContains")) {
        return fail(
            $here,
            "maxContains",
            "must contain at most " + limitText($node, "maxContains") +
                " matching items");
    }
    def out as Outcome init pass();
    $out.hits = $hits;
    return $out;
}

/**
 * `uniqueItems`: no two items may be equal, by JSON Schema's equality.
 *
 * Each item is keyed by `sameKey`, which is equal exactly for equal items,
 * so one map lookup per item finds a duplicate: linear in the array's size.
 *
 * @param node {json.Value} the schema object
 * @param here {Here} its position
 * @param inst {json.Value} the array
 * @return {Outcome} the outcome
 */
func uniqueItems(node as json.Value, here as Here, inst as json.Value) {
    if (kindAt($node, "/uniqueItems") != "bool") {
        badSchema($here, "uniqueItems must be a boolean");
    }
    if (not json.asBool($node, "/uniqueItems")) {
        return pass();
    }
    def first as map of string to int init {};
    for (def i in 0..json.length($inst)) {
        def key as string init sameKey(json.get($inst, "/" + convert.toString($i)));
        if (maps.has($first, $key)) {
            def which as string init convert.toString($first[$key]) + " and " +
                convert.toString($i);
            return fail($here, "uniqueItems", "items " + $which + " are equal");
        }
        $first[$key] = $i;
    }
    return pass();
}

/**
 * A text that is the same for two values exactly when JSON Schema calls
 * them equal: an integer and a whole float by their digits;
 * any other float by its shortest round-trip text; objects with their keys
 * sorted. Each kind starts with its own character, so no two kinds collide.
 *
 * @param v {json.Value} the value
 * @return {string} its key
 */
func sameKey(v as json.Value) {
    match (json.typeOf($v)) {
        # Every digit, outside int64 too.
        when "int" { return "n" + json.encode($v); }
        when "float" {
            def f as float init json.asFloat($v);
            if (fitsInt($f)) {
                return "n" + convert.toString(math.trunc($f));
            }
            if (isWhole($f)) {
                return "n" + wholeDigits($f);
            }
            return "n" + convert.toString($f);
        }
        when "list" {
            def parts as list of string init [];
            for (def i in 0..json.length($v)) {
                $parts[] = sameKey(json.get($v, "/" + convert.toString($i)));
            }
            return "[" + strings.join($parts, ",") + "]";
        }
        when "map" {
            def parts as list of string init [];
            for (def k in json.keys($v)) {
                $parts[] = json.encode($k) + ":" + sameKey(json.get($v, childPointer("", $k)));
            }
            return '{' + strings.join(lists.sort($parts), ",") + '}';
        }
        else { return json.encode($v); }
    }
}

/**
 * Every digit of a whole float outside the int range, as JSON writes the
 * equal integer.
 *
 * @param f {float} a whole number of 2^63 or more, or below -2^63
 * @return {string} its digits
 */
func wholeDigits(f as float) {
    # Such a float is a multiple of 2^11, so each division is exact.
    def part as float init $f;
    def power as int init 0;
    while (not fitsInt($part)) {
        $part = $part / 2048.0;
        $power = $power + 11;
    }
    return convert.toString(decimal.mul(math.trunc($part), decimal.pow(2, $power)));
}

/**
 * `unevaluatedItems`: every item no other keyword evaluated must pass.
 *
 * @param s {Schema} the compiled schema
 * @param node {json.Value} the schema object
 * @param here {Here} its position
 * @param inst {json.Value} the value
 * @param seen {Outcome} what the schema object's other keywords evaluated
 * @return {Outcome} the outcome, annotating every item when it passed
 */
func unevaluatedItems(
    s as Schema,
    node as json.Value,
    here as Here,
    inst as json.Value,
    seen as Outcome) {
    if (json.typeOf($inst) != "list" or not $seen.valid) {
        return pass();
    }
    def sub as json.Value init json.get($node, "/unevaluatedItems");
    def acc as Outcome init pass();
    for (def i in $seen.items..json.length($inst)) {
        if (maps.has($seen.hits, convert.toString($i))) {
            continue;
        }
        $acc = merge($acc, item($s, $sub, $here, "/unevaluatedItems", $inst, $i));
        if ($here.fast and not $acc.valid) {
            return $acc;
        }
    }
    $acc.items = json.length($inst);
    return $acc;
}
