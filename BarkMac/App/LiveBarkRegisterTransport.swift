import Foundation

/// The only URLSession in the Mac target. Callers must pass a request that
/// RegistrationGate already allowed. Nothing calls this during launch.
enum LiveBarkRegisterTransport {
    static func send(_ request: RegistrationRequest, completion: @escaping (Result<Data, Error>) -> Void) {
        var payload: [String: String] = [:]
        if let token = request.query["devicetoken"], !token.isEmpty {
            payload["device_token"] = token
        }
        if let deviceType = request.query["device_type"], !deviceType.isEmpty {
            payload["device_type"] = deviceType
        }
        if let key = request.query["key"], !key.isEmpty {
            payload["device_key"] = key
        }
        guard JSONSerialization.isValidJSONObject(payload),
              let body = try? JSONSerialization.data(withJSONObject: payload)
        else {
            completion(.failure(TransportError.badURL))
            return
        }
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = body
        let task = URLSession.shared.dataTask(with: urlRequest) { data, response, error in
            if let error {
                completion(.failure(error))
                return
            }
            if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                completion(.failure(TransportError.rejected))
                return
            }
            completion(.success(data ?? Data()))
        }
        task.resume()
    }

    enum TransportError: Error {
        case badURL
        case rejected
    }
}
