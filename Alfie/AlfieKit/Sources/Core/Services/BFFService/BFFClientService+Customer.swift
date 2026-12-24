import AlicerceLogging
import BFFGraph
import Foundation
import Model

public extension BFFClientService {
    func customerLoginMethod() async throws -> SignInMethod {
        log.info("customerLoginMethod →")

        do {
            let response = try await executor.fetch(BFFGraphAPI.CustomerLoginMethodQuery())
            guard let method = response.customerLoginMethod.convertToSignInMethod() else {
                log.error("customerLoginMethod ← unknown method \(response.customerLoginMethod.rawValue)")
                throw BFFRequestError(type: .generic)
            }

            log.info("customerLoginMethod ← \(method)")

            return method
        } catch {
            log.error("customerLoginMethod failed: \(error)")
            throw error
        }
    }

    func customerLoginWithPassword(email: String, password: String) async throws -> CustomerSessionToken {
        log.info("customerLoginWithPassword →")

        do {
            let response = try await executor.perform(
                BFFGraphAPI.CustomerLoginWithPasswordMutation(email: email, password: password),
                mapError: { $0.mappingInvalidCredentials() }
            )
            let fragment = response.customerLoginWithPassword.fragments.customerSessionTokenFragment
            guard let token = fragment.convertToCustomerSessionToken() else {
                log.error("customerLoginWithPassword ← unreadable expiresAt")
                throw BFFRequestError(type: .generic)
            }

            log.info("customerLoginWithPassword ← signed in")

            return token
        } catch {
            log.error("customerLoginWithPassword failed: \((error as? BFFRequestError)?.type ?? .generic)")
            throw error
        }
    }

    func customerLoginStart() async throws -> URL {
        log.info("customerLoginStart →")

        do {
            let response = try await executor.perform(BFFGraphAPI.CustomerLoginStartMutation())
            guard
                let url = URL(string: response.customerLoginStart.fragments.customerLoginStartFragment.url),
                url.scheme?.lowercased() == "https"
            else {
                log.error("customerLoginStart ← unreadable or non-https url")
                throw BFFRequestError(type: .generic)
            }

            log.info("customerLoginStart ← started")

            return url
        } catch {
            log.error("customerLoginStart failed: \((error as? BFFRequestError)?.type ?? .generic)")
            throw error
        }
    }

    func customerLoginComplete(code: String, state: String) async throws -> CustomerSessionToken {
        log.info("customerLoginComplete →")

        do {
            let response = try await executor.perform(
                BFFGraphAPI.CustomerLoginCompleteMutation(code: code, state: state),
                mapError: { $0.mappingLoginStateMismatch() }
            )
            let fragment = response.customerLoginComplete.fragments.customerSessionTokenFragment
            guard let token = fragment.convertToCustomerSessionToken() else {
                log.error("customerLoginComplete ← unreadable expiresAt")
                throw BFFRequestError(type: .generic)
            }

            log.info("customerLoginComplete ← signed in")

            return token
        } catch {
            log.error("customerLoginComplete failed: \((error as? BFFRequestError)?.type ?? .generic)")
            throw error
        }
    }

    func me(authorizedBy token: CustomerSessionToken?) async throws -> Customer {
        log.info("me →")

        do {
            let response = try await executor.fetch(
                BFFGraphAPI.MeQuery(),
                customerToken: token?.token
            )

            log.info("me ← customer")

            return response.me.fragments.customerFragment.convertToCustomer()
        } catch {
            log.error("me failed: \((error as? BFFRequestError)?.type ?? .generic)")
            throw error
        }
    }

    func customerLogout(token: String) async throws {
        log.info("customerLogout →")

        do {
            let response = try await executor.perform(
                BFFGraphAPI.CustomerLogoutMutation(),
                customerToken: token
            )

            log.info("customerLogout ← \(response.customerLogout)")
        } catch {
            log.error("customerLogout failed: \((error as? BFFRequestError)?.type ?? .generic)")
            throw error
        }
    }
}
