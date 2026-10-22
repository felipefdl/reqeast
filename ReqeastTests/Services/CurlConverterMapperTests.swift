//
//  CurlConverterMapperTests.swift
//  ReqeastTests
//

import Foundation
import Testing
@testable import Reqeast

@Suite("CurlConverterMapper")
struct CurlConverterMapperTests {

    @Test func mapsBasicFields() {
        let json = CurlConverterJSON(
            url: "https://example.com",
            rawUrl: "https://example.com",
            method: "get"
        )
        let result = CurlConverterMapper.map(json)
        #expect(result.data.method == "GET")
        #expect(result.data.url == "https://example.com")
        #expect(result.cookies.isEmpty)
    }

    @Test func mapsCookies() {
        let json = CurlConverterJSON(
            url: "https://example.com",
            rawUrl: "https://example.com",
            method: "get",
            cookies: ["session": "abc", "token": "xyz"]
        )
        let result = CurlConverterMapper.map(json)
        #expect(result.cookies["session"] == "abc")
        #expect(result.cookies["token"] == "xyz")
    }

    @Test func mapsQueryParams() {
        let json = CurlConverterJSON(
            url: "https://example.com",
            rawUrl: "https://example.com?q=test",
            method: "get",
            queries: ["q": .single("test"), "tags": .array(["a", "b"])]
        )
        let result = CurlConverterMapper.map(json)
        #expect(result.data.queryParams.count == 3) // q + tags[a] + tags[b]
        #expect(result.data.queryParams.contains { $0.name == "q" && $0.value == "test" })
        #expect(result.data.queryParams.contains { $0.name == "tags" && $0.value == "a" })
        #expect(result.data.queryParams.contains { $0.name == "tags" && $0.value == "b" })
    }

    @Test func mapsAuth() {
        let json = CurlConverterJSON(
            url: "https://example.com",
            rawUrl: "https://example.com",
            method: "get",
            auth: CurlAuth(user: "admin", password: "secret")
        )
        let result = CurlConverterMapper.map(json)
        #expect(result.data.basicAuthUser == "admin")
        #expect(result.data.basicAuthPassword == "secret")
    }

    @Test func mapsHeaders() {
        let json = CurlConverterJSON(
            url: "https://example.com",
            rawUrl: "https://example.com",
            method: "get",
            headers: ["Accept": "application/json"]
        )
        let result = CurlConverterMapper.map(json)
        #expect(result.data.headers.count == 1)
        #expect(result.data.headers[0].name == "Accept")
    }

    @Test func mapsInsecure() {
        let json = CurlConverterJSON(
            url: "https://example.com",
            rawUrl: "https://example.com",
            method: "get",
            insecure: false
        )
        let result = CurlConverterMapper.map(json)
        #expect(result.data.insecure)
    }

    @Test func mapsRawBody() {
        let json = CurlConverterJSON(
            url: "https://example.com",
            rawUrl: "https://example.com",
            method: "post",
            body: "{\"key\":\"value\"}"
        )
        let result = CurlConverterMapper.map(json)
        #expect(result.data.body == "{\"key\":\"value\"}")
    }

    @Test func mapsFormEncodedBodyVerbatim() {
        let json = CurlConverterJSON(
            url: "https://example.com",
            rawUrl: "https://example.com",
            method: "post",
            body: "name=John%20Doe&age=30"
        )
        let result = CurlConverterMapper.map(json)
        #expect(result.data.body == "name=John%20Doe&age=30")
    }

    @Test func mapsMultipartFields() {
        let json = CurlConverterJSON(
            url: "https://example.com",
            rawUrl: "https://example.com",
            method: "post",
            data: ["name": "John"],
            files: ["avatar": "me.png"]
        )
        let result = CurlConverterMapper.map(json)
        #expect(result.data.bodyIsForm)
        #expect(result.data.formFields.contains { $0.name == "avatar" && $0.value == "@me.png" })
        #expect(result.data.formFields.contains { $0.name == "name" && $0.value == "John" })
    }

    @Test func mapsRedirectsAndTimeout() {
        let json = CurlConverterJSON(
            url: "https://example.com",
            rawUrl: "https://example.com",
            method: "get",
            followRedirects: true,
            maxRedirects: 3,
            timeout: 2.5
        )
        let result = CurlConverterMapper.map(json)
        #expect(result.data.followRedirects == true)
        #expect(result.data.maxRedirects == 3)
        #expect(result.data.timeoutSeconds == 3)
    }
}
