//
//  SpecImportRelativeServersTests.swift
//  ReqeastTests
//

import Foundation
import Testing
@testable import Reqeast

@Suite("SpecImportMapper relative servers")
struct SpecImportRelativeServersTests {

    private func environment(_ variables: [(String, String)]) -> ApiEnvironment {
        ApiEnvironment(
            id: UUID(),
            projectId: UUID(),
            name: "Server 1",
            variables: variables.map { EnvironmentVariable(key: $0.0, value: $0.1, enabled: true) },
            isActive: true
        )
    }

    @Test func relativeServerResolvesAgainstFetchedURL() {
        let resolved = SpecImportMapper.resolvingRelativeServers(
            in: [environment([("base_url", "/api/v3"), ("orders_base_url", "/orders"), ("token", "/not-a-url")])],
            sourceURL: "https://specs.orbit.test/api/v3/openapi.json"
        )
        let values = Dictionary(uniqueKeysWithValues: resolved[0].variables.map { ($0.key, $0.value) })
        #expect(values["base_url"] == "https://specs.orbit.test/api/v3")
        #expect(values["orders_base_url"] == "https://specs.orbit.test/orders")
        #expect(values["token"] == "/not-a-url")
    }

    @Test func fileImportsAndAbsoluteServersStayUnchanged() {
        let environments = [environment([("base_url", "/api/v3")])]
        #expect(SpecImportMapper.resolvingRelativeServers(
            in: environments,
            sourceURL: "/Users/zarek/spec.yaml"
        ) == environments)
        let absolute = [environment([("base_url", "https://api.orbit.test/v1")])]
        #expect(SpecImportMapper.resolvingRelativeServers(
            in: absolute,
            sourceURL: "https://specs.orbit.test/openapi.json"
        ) == absolute)
    }
}
