//
//  CurlConverterMapper.swift
//  Reqeast
//

import Foundation

enum CurlConverterMapper {

    static func map(_ json: CurlConverterJSON) -> ParsedImportResult {
        var data = ImportedRequestData()

        data.method = json.method.uppercased()
        data.url = json.url

        // Headers
        if let headers = json.headers {
            data.headers = headers.map { (name: $0.key, value: $0.value) }
        }

        // Query params from curlconverter's parsed queries
        if let queries = json.queries {
            for (key, value) in queries {
                switch value {
                case .single(let v):
                    data.queryParams.append((name: key, value: v))
                case .array(let values):
                    for v in values {
                        data.queryParams.append((name: key, value: v))
                    }
                }
            }
        }

        // Auth
        if let auth = json.auth {
            data.basicAuthUser = auth.user
            data.basicAuthPassword = auth.password
        }

        // Body: curlconverter hands back the verbatim `-d` payload
        data.body = json.body

        // Multipart form (-F): file parts plus text fields
        if json.files != nil || json.data != nil {
            data.bodyIsForm = true
            for (key, value) in json.files ?? [:] {
                data.formFields.append((name: key, value: "@\(value)"))
            }
            for (key, value) in json.data ?? [:] {
                data.formFields.append((name: key, value: value))
            }
        }

        // Insecure
        if json.insecure != nil {
            data.insecure = true
        }

        // Redirects and timeout
        data.followRedirects = json.followRedirects
        data.maxRedirects = json.maxRedirects
        if let timeout = json.timeout, timeout > 0 {
            data.timeoutSeconds = max(1, Int(timeout.rounded(.up)))
        }

        // Cookies
        let cookies = json.cookies ?? [:]

        return ParsedImportResult(data: data, cookies: cookies)
    }
}
