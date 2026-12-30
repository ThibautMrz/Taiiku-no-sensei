import SwiftData
import Testing

@testable import Sensei

struct ModelRulesTests {
    /// The rules CloudKit sets, so that synchronisation can be turned on later.
    @Test func schemaFitsCloudKit() {
        let entities = SenseiDatabase.schema.entities
        #expect(entities.count == 13)
        for entity in entities {
            for attribute in entity.attributes {
                let name = "\(entity.name).\(attribute.name)"
                #expect(attribute.isOptional || attribute.defaultValue != nil, "\(name) has no default value")
                #expect(!attribute.isUnique, "\(name) is unique")
            }
            for relationship in entity.relationships {
                #expect(relationship.isOptional, "\(entity.name).\(relationship.name) is not optional")
            }
        }
    }
}
