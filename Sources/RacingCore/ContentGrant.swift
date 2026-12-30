/// Owned content has a stable key across providers. Each store verifies its own grants.
public enum ContentGrant: String, Codable, Sendable {
    case coast = "cosmetics.coast.v1"
}
