# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.29.0

# jsonschema - white-box tests for the registry topic.
# Spliced into jsonschema_test.j via include - run with:
#   jennifer test src/jsonschema_test.j

func testSuiteAnchor() {
    assertSuite("anchor.json");
}

func testSuiteRefRemote() {
    assertSuite("refRemote.json");
}

func testSuiteVocabulary() {
    assertSuite("vocabulary.json");
}

func testOptionalAnchor() {
    assertSuite("optional/anchor.json");
}

func testOptionalId() {
    assertSuite("optional/id.json");
}

func testOptionalNoSchema() {
    assertSuite("optional/no-schema.json");
}

func testOptionalRefOfUnknownKeyword() {
    assertSuite("optional/refOfUnknownKeyword.json");
}

func testOptionalUnknownKeyword() {
    assertSuite("optional/unknownKeyword.json");
}

func testOptionalCrossDraft() {
    assertSuite("optional/cross-draft.json");
}

func testOptionalFormatAssertion() {
    assertSuite("optional/format-assertion.json");
}

func failRegisterRelative() {
    register(registry(), "relative.json", json.decode("true"));
}

func failBadPercentRef() {
    validate(compile(json.decode('{"$ref": "#/%ZZ"}')), json.decode("1"));
}

func testBadPercentRefIsASchemaError() {
    testing.assertThrows("failBadPercentRef", ERROR_KIND);
}

func testRegisterNeedsAnAbsoluteUri() {
    testing.assertThrows("failRegisterRelative", ERROR_KIND);
}

func failCompileScalar() {
    compile(json.decode("3"));
}

func testCompileRejectsAScalar() {
    testing.assertThrows("failCompileScalar", ERROR_KIND);
}

func testRegisteredDocumentIsReachable() {
    def reg as Registry init register(
        registry(),
        "https://example.com/positive.json",
        json.decode('{"minimum": 1}'));
    def s as Schema init compileWith(
        json.decode('{"$ref": "https://example.com/positive.json"}'),
        $reg);
    testing.assertTrue(isValid($s, json.decode("5")));
    testing.assertFalse(isValid($s, json.decode("0")));
}

func testCompileUsesTheRootId() {
    def s as Schema init compile(json.decode('{"$id": "https://example.com/a/root.json"}'));
    testing.assertEqual($s.base, "https://example.com/a/root.json");
    testing.assertEqual(compile(json.decode("true")).base, DEFAULT_BASE);
}

func testIndexRecordsAnchorsAndEmbeddedResources() {
    def doc as json.Value init json.decode('{"$id": "https://x.test/r",' +
        ' "$defs": {"a": {"$anchor": "here"}, "b": {"$id": "b.json", "$dynamicAnchor": "d"}}}');
    def reg as Registry init indexDocument(registry(), $doc, DEFAULT_BASE);
    testing.assertTrue(maps.has($reg.resources, "https://x.test/r"));
    testing.assertTrue(maps.has($reg.resources, "https://x.test/b.json"));
    testing.assertEqual($reg.anchors["https://x.test/r#here"], "https://x.test/r#/$defs/a");
    testing.assertTrue(maps.has($reg.dynamic, "https://x.test/b.json#d"));
}

func testMetaSchemasLoadOnlyWhenReferenced() {
    testing.assertFalse(compile(json.decode('{"type": "string"}')).registry.meta);
    def s as Schema init compile(json.decode('{"$ref": ' +
        '"https://json-schema.org/draft/2020-12/schema"}'));
    testing.assertTrue($s.registry.meta);
    testing.assertTrue(isValid($s, json.decode('{"type": "string"}')));
    testing.assertFalse(isValid($s, json.decode('{"type": 3}')));
    testing.assertEqual(len(metaDocuments()), 8);
}

func testRefersToMeta() {
    testing.assertTrue(refersToMeta(json.decode('{"$ref": ' +
        '"https://json-schema.org/draft/2020-12/meta/core"}')));
    testing.assertFalse(refersToMeta(json.decode('{"$ref": "#/$defs/a"}')));
}

func testSubschemasSkipsData() {
    def node as json.Value init json.decode('{"properties": {"a/b": true},' +
        ' "allOf": [true, false], "not": true, "enum": [{"$id": "x"}]}');
    def found as list of string init subschemas($node);
    testing.assertContains($found, "/properties/a~1b");
    testing.assertContains($found, "/allOf/1");
    testing.assertContains($found, "/not");
    testing.assertEqual(len($found), 4);
}

func testResolveRefFollowsPointersAndAnchors() {
    def s as Schema init compile(json.decode('{"$defs": {"n": {"$anchor": "num",' +
        ' "type": "number"}}}'));
    testing.assertEqual(resolveRef($s, $s.base, "#/$defs/n").location, DEFAULT_BASE + "#/$defs/n");
    testing.assertEqual(json.asString(resolveRef($s, $s.base, "#num").node, "/type"), "number");
    testing.assertEqual(resolveRef($s, $s.base, "#nowhere").location, "");
    testing.assertEqual(resolveRef($s, $s.base, "https://elsewhere.test/x").location, "");
}

func testWalkPointerPicksUpIds() {
    def doc as json.Value init json.decode('{"$defs": {"inner": {"$id": "sub/inner.json",' +
        ' "type": "string"}}}');
    def t as Target init walkPointer($doc, "https://x.test/root.json", "/$defs/inner", "loc");
    testing.assertEqual($t.base, "https://x.test/sub/inner.json");
    testing.assertEqual(
        walkPointer($doc, "https://x.test/root.json", "/missing", "loc").location,
        "");
}

func testUriHelpers() {
    testing.assertEqual(stripFragment("https://a.test/x#frag"), "https://a.test/x");
    testing.assertEqual(stripFragment("https://a.test/x"), "https://a.test/x");
    testing.assertEqual(fragmentOf("https://a.test/x#/a/b"), "/a/b");
    testing.assertEqual(fragmentOf("https://a.test/x"), "");
    testing.assertTrue(isAbsolute("urn:example:a"));
    testing.assertFalse(isAbsolute("a/b.json"));
}

func testAssertFormatsTogglesFormat() {
    def s as Schema init compile(json.decode('{"format": "ipv4"}'));
    testing.assertTrue(isValid($s, json.decode('"not an address"')));
    testing.assertFalse(isValid(assertFormats($s, true), json.decode('"not an address"')));
}

func testDialectFallsBack() {
    def s as Schema init compile(json.decode('{"type": "string"}'));
    testing.assertEqual(dialect($s, $s.base, STANDARD_META, ""), DIALECT_VALIDATION);
    testing.assertEqual(dialect($s, $s.base, "https://nowhere.test/meta", ""), DIALECT_VALIDATION);
    testing.assertEqual(rootFlags($s), DIALECT_VALIDATION);
    testing.assertTrue($s.validation);
}

func testRefDecodingLetsTheCallLimitThrough() {
    for (def outcome in nearTheLimit("ref")) {
        testing.assertTrue($outcome == "true" or $outcome == "limit");
    }
}

func failUnknownRequiredVocabulary() {
    def reg as Registry init register(
        registry(),
        "https://example.test/meta",
        json.decode('{"$vocabulary": {"https://json-schema.org/draft/2020-12/vocab/core": true,' +
            ' "https://example.test/vocab/unknown": true}}'));
    compileWith(json.decode('{"$schema": "https://example.test/meta"}'), $reg);
}

func testUnknownRequiredVocabularyIsRefused() {
    testing.assertThrows("failUnknownRequiredVocabulary", ERROR_KIND);
    def reg as Registry init register(
        registry(),
        "https://example.test/meta",
        json.decode('{"$vocabulary": {"https://json-schema.org/draft/2020-12/vocab/validation":' +
            ' true, "https://example.test/vocab/unknown": false}}'));
    def s as Schema init compileWith(
        json.decode('{"$schema": "https://example.test/meta", "type": "string"}'),
        $reg);
    testing.assertFalse(isValid($s, json.decode("1")));
}

func testVocabulariesArePerResource() {
    def reg as Registry init register(
        registry(),
        "https://example.test/novalid",
        json.decode('{"$vocabulary": {"https://json-schema.org/draft/2020-12/vocab/core": true,' +
            ' "https://json-schema.org/draft/2020-12/vocab/applicator": true}}'));
    $reg = register(
        $reg,
        "https://example.test/int",
        json.decode('{"$schema": "https://json-schema.org/draft/2020-12/schema",' +
            ' "type": "integer"}'));
    def s as Schema init compileWith(
        json.decode('{"$schema": "https://example.test/novalid",' +
            ' "$ref": "https://example.test/int", "minimum": 5}'),
        $reg);
    testing.assertFalse($s.validation);
    testing.assertFalse(isValid($s, json.decode('"x"')));
    testing.assertTrue(isValid($s, json.decode("1")));
    def nested as Schema init compileWith(
        json.decode('{"$schema": "https://example.test/novalid",' +
            ' "properties": {"a": {"$id": "https://example.test/a",' +
            ' "$schema": "https://json-schema.org/draft/2020-12/schema", "type": "integer"}},' +
            ' "type": "object"}'),
        $reg);
    testing.assertFalse(isValid($nested, json.decode('{"a": "x"}')));
    testing.assertTrue(isValid($nested, json.decode("3")));
}

func testCompileResolvesAhead() {
    def s as Schema init compile(json.decode('{"$defs": {"n": {"pattern": "a.b",' +
        ' "patternProperties": {"^x": true}}}, "$ref": "#/$defs/n"}'));
    testing.assertTrue(maps.has($s.targets, DEFAULT_BASE + " #/$defs/n"));
    testing.assertEqual($s.bases[DEFAULT_BASE + " #/$defs/n"], DEFAULT_BASE);
    testing.assertEqual($s.patterns["^x"], "^x");
    testing.assertTrue(strings.startsWith($s.patterns["a.b"], "a[^"));
    def meta as Schema init compile(json.decode('{"$ref": ' +
        '"https://json-schema.org/draft/2020-12/schema"}'));
    testing.assertTrue(maps.has(
        $meta.targets,
        "https://json-schema.org/draft/2020-12/schema meta/core"));
    testing.assertTrue(maps.has(
        $meta.targets,
        "https://json-schema.org/draft/2020-12/meta/core #meta"));
}

func compileText(text as string) {
    return compile(json.decode($text));
}

func testAnIdWithAFragmentIsRefused() {
    for (def id in ["#p", "#/properties/p", "https://example.test/s#p"]) {
        def text as string init '{"properties": {"p": {"$id": ' + json.encode($id) +
            ', "type": "string"}, "q": {"$ref": "#"}}}';
        testing.assertThrowsArgs("compileText", [$text], ERROR_KIND);
    }
    testing.assertThrowsArgs("compileText", ['{"$id": "https://example.test/s#p"}'], ERROR_KIND);
    # An empty fragment names the same resource.
    testing.assertEqual(
        compileText('{"$id": "https://example.test/s#"}').base,
        "https://example.test/s");
}

func testAnIdWithAFragmentIsRefusedWhereARefFindsIt() {
    def s as Schema init compileText('{"$ref": "#/x-parts/a", "x-parts": {"a": {"allOf": [' +
        '{"$id": "#b"}]}}}');
    testing.assertThrowsArgs("validate", [$s, json.decode("1")], ERROR_KIND);
}

func testAnIdentifierBelongsToOneSchema() {
    for (def text in [
        '{"properties": {"p": {"$id": ""}}}',
        '{"$id": "https://example.test/s", "not": {"$id": "s", "type": "null"}}',
        '{"$defs": {"a": {"$id": "x", "type": "null"}, "b": {"$id": "x"}}}',
        '{"$defs": {"a": {"$anchor": "x", "type": "null"}, "b": {"$anchor": "x"}}}',
        '{"$defs": {"a": {"$anchor": "x"}, "b": {"$dynamicAnchor": "x"}}}',
        '{"$id": "https://json-schema.org/draft/2020-12/schema", "type": "null"}'
    ]) {
        testing.assertThrowsArgs("compileText", [$text], ERROR_KIND);
    }
    # The same name in two resources, both anchors on one schema, and one
    # schema bundled twice are fine.
    compileText('{"$defs": {"a": {"$id": "a", "$anchor": "x"}, "b": {"$anchor": "x"}}}');
    compileText('{"$anchor": "x", "$dynamicAnchor": "x"}');
    compileText('{"$defs": {"a": {"$id": "x", "$anchor": "y"}, "b": {"$id": "x", "$anchor": "y"}}}');
}

func testARegisteredUriIsNotReplaced() {
    def uri as string init "https://example.test/r";
    def reg as Registry init register(registry(), $uri, json.decode('{"type": "null"}'));
    testing.assertThrowsArgs("register", [$reg, $uri, json.decode("true")], ERROR_KIND);
    testing.assertThrowsArgs(
        "compileWith",
        [json.decode('{"$id": "https://example.test/r"}'), $reg],
        ERROR_KIND);
    testing.assertEqual(register($reg, $uri, json.decode('{"type": "null"}')), $reg);
    for (def text in metaDocuments()) {
        def doc as json.Value init json.decode($text);
        def id as string init json.asString($doc, "/$id");
        testing.assertThrowsArgs("register", [registry(), $id, json.decode("false")], ERROR_KIND);
        def own as Registry init register(registry(), $id, $doc);
        testing.assertTrue(maps.has($own.resources, $id));
    }
}
