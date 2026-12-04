import Foundation

struct MockSchoolEmailDomainRepository: SchoolEmailDomainRepository {
    func fetchDomains() async throws -> [String] {
        ["g.eulji.ac.kr", "eulji.ac.kr"]
    }
}
