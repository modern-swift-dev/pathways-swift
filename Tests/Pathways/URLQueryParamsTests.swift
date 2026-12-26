import Foundation
@testable import Pathways
import Testing

@Suite(.serialized) struct URLQueryParamsTests {

    @Test func `query parameters are delivered`() throws {
        let url = try #require(URL(string: "https://example.com/path?one=1&two=2"))

        let params = PathwayRequest(url: url, supportFragmentParams: false).parameters

        #expect(params == ["one": "1", "two": "2"])
    }

    @Test func `fragment params returns items after question mark`() throws {
        let url = try #require(URL(string: "https://example.com/path#section?token=abc&mode=edit"))

        let params = PathwayRequest(url: url, supportFragmentParams: true).parameters

        #expect(params == ["token": "abc", "mode": "edit"])
    }

    @Test func `fragment params ignores fragments without query separator`() throws {
        let url = try #require(URL(string: "https://example.com/path#section"))

        #expect(PathwayRequest(url: url, supportFragmentParams: true).parameters.isEmpty)
    }

    @Test func `fragment params ignores malformed pairs and keeps flags`() throws {
        let url = try #require(URL(string: "https://example.com/path#section?valid=yes&flag&empty=&=nameless&too=many=parts"))

        let params = PathwayRequest(url: url, supportFragmentParams: true).parameters

        #expect(params == ["valid": "yes", "flag": "", "empty": "", "too": "many=parts"])
    }

    @Test func `fragment values keep equals signs like query values`() throws {
        let url = try #require(URL(string: "https://example.com/path?query=YWI=&q2=a==#section?token=YWI=&t2=a=="))
        #expect(PathwayRequest(url: url, supportFragmentParams: true).parameters == ["query": "YWI=", "q2": "a==", "token": "YWI=", "t2": "a=="])
    }

    @Test(arguments: [false, true]) func `valueless parameters are empty strings`(_ supportFragmentParams: Bool) throws {
        let url = try #require(URL(string: "https://example.com/path?debug&term=a+b#section?verbose"))
        let expected = supportFragmentParams
            ? ["debug": "", "term": "a+b", "verbose": ""]
            : ["debug": "", "term": "a+b"]
        #expect(PathwayRequest(url: url, supportFragmentParams: supportFragmentParams).parameters == expected)
    }

    @Test func `fragment parameters combine with query parameters`() throws {
        let url = try #require(URL(string: "https://example.com/path?q=1#section?f=2"))

        let params = PathwayRequest(url: url, supportFragmentParams: true).parameters

        #expect(params == ["q": "1", "f": "2"])
    }

    @Test func `fragment parameters decode only after splitting`() throws {
        let url = try #require(URL(string: "https://example.com/path#complete?token=a%26b%3Dc&name=hello%20world&literal=a%2520b&question=a%3Fb&encoded%26key=value"))
        #expect(PathwayRequest(url: url, supportFragmentParams: true).parameters == [
            "token": "a&b=c",
            "name": "hello world",
            "literal": "a%20b",
            "question": "a?b",
            "encoded&key": "value"
        ])
    }

    @Test(arguments: [false, true]) func `consolidated parameters keep last duplicate and flags`(_ supportFragmentParams: Bool) throws {
        let url =
            try #require(
                URL(
                    string: "https://example.com/path?duplicate=first&duplicate=last&deleted=value&deleted&empty=&token=query#section?token=fragment&duplicate=fragmentFirst&duplicate=fragmentLast&empty=&=ignored&missing&too=many=parts"
                )
            )
        let expected = supportFragmentParams
            ? ["duplicate": "fragmentLast", "deleted": "", "empty": "", "missing": "", "token": "fragment", "too": "many=parts"]
            : ["duplicate": "last", "deleted": "", "empty": "", "token": "query"]
        #expect(PathwayRequest(url: url, supportFragmentParams: supportFragmentParams).parameters == expected)
    }

    @Test func `consolidated parameters preserve encoded separators`() throws {
        let url = try #require(URL(string: "https://example.com/path?query=a%26b%3Dc#section?encoded%26key=a%3Db%26c&literal=a%2520b&question=a%3Fb"))
        #expect(PathwayRequest(url: url, supportFragmentParams: true).parameters == [
            "query": "a&b=c",
            "encoded&key": "a=b&c",
            "literal": "a%20b",
            "question": "a?b"
        ])
    }

    @Test(arguments: [
        "https://example.com/path",
        "https://example.com/path?#section?",
        "https://example.com/path#section"
    ]) func `consolidated parameters handle empty queries`(_ address: String) throws {
        let url = try #require(URL(string: address))
        #expect(PathwayRequest(url: url, supportFragmentParams: true).parameters.isEmpty)
        #expect(PathwayRequest(url: url, supportFragmentParams: false).parameters.isEmpty)
    }

}
