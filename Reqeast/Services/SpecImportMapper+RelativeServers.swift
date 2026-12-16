//
//  SpecImportMapper+RelativeServers.swift
//  Reqeast
//

import Foundation

extension SpecImportMapper {
    /// OpenAPI allows a relative server URL (`/api/v3`), meaning relative to where the document was
    /// served. For a spec fetched over HTTP(S), make `base_url` and `<name>_base_url` values absolute
    /// against that address so imported requests are sendable as is. File imports have no such base
    /// and are left unchanged.
    static func resolvingRelativeServers(
        in environments: [ApiEnvironment],
        sourceURL: String?
    ) -> [ApiEnvironment] {
        guard let sourceURL,
              let base = URL(string: sourceURL),
              let scheme = base.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            return environments
        }
        return environments.map { environment in
            var environment = environment
            environment.variables = environment.variables.map { variable in
                guard variable.key == "base_url" || variable.key.hasSuffix("_base_url"),
                      !variable.value.isEmpty,
                      !variable.value.contains("://"),
                      !variable.value.contains("{{"),
                      let resolved = URL(string: variable.value, relativeTo: base)?.absoluteString else {
                    return variable
                }
                var variable = variable
                variable.value = resolved
                return variable
            }
            return environment
        }
    }
}
