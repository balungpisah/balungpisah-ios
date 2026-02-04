import Foundation

enum AppConfigEXAMPLE { //Rename this to AppConfig
    static let environment: AppEnvironment = .production // .development

    public static let apiBaseURL = "http://<backend_api>:<backend_port>"
    public static let logtoEndpoint = "http://<logtourl>:<logtoport>"

    static let apiVersion = "v1"
    public static let logtoAppId = "<logotoAppId>"
    public static let logtoAppSecret = "<logtoAppSecret>"
    
}
