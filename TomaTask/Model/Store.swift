//
//  Store.swift
//  TomaTask
//
//  Created by Giuseppe Cosenza on 31/10/24.
//


import Foundation
import StoreKit

//alias
typealias RenewalInfo = StoreKit.Product.SubscriptionInfo.RenewalInfo //The Product.SubscriptionInfo.RenewalInfo provides information about the next subscription renewal period.
typealias RenewalState = StoreKit.Product.SubscriptionInfo.RenewalState // the renewal states of auto-renewable subscriptions.

@Observable
class Store {
    private(set) var subscriptions: [Product] = []
    /// What the person owns, straight from StoreKit's transactions. IDs rather than products, because a plan
    /// that is no longer sold can't be looked up, and its subscribers must keep Pro.
    private(set) var purchasedProductIDs: Set<String> = []
    private var subscriptionGroupStatus: RenewalState?
    var isLoading: Bool = true

    static let weeklyID = "pt_499_1w"
    static let yearlyID = "pt_4999_1y_7d0"
    static let monthlyID = "pt_499_1m_7d0"
    static let lifetimeID = "pt_lifetime"
    private let productIds: [String] = [Store.monthlyID, Store.yearlyID, Store.lifetimeID]
    
    let groupId: String = "21571698"

    /// Lets screenshot runs launched outside Xcode (no StoreKit config) reach Pro screens.
    static var bypassPaywall: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-bypassPaywall")
        #else
        return false
        #endif
    }
    
    var updateListenerTask : Task<Void, Error>? = nil
    
    init() {
        //start a transaction listern as close to app launch as possible so you don't miss a transaction
        updateListenerTask = listenForTransactions()
        
        Task { [weak self] in
            await self?.requestProducts()
            await self?.updateCustomerProductStatus()
            await MainActor.run { [self] in self?.isLoading = false }

            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                await self?.updateCustomerProductStatus()
            }
        }
    }
    
    deinit {
        updateListenerTask?.cancel()
    }
    
    func listenForTransactions() -> Task<Void, Error> {
        return Task.detached {
            //Iterate through any transactions that don't come from a direct call to `purchase()`.
            for await result in Transaction.updates {
                do {
                    let transaction = try self.checkVerified(result)
                    // deliver products to the user
                    await self.updateCustomerProductStatus()
                    
                    await transaction.finish()
                } catch {
                    print("transaction failed verification")
                }
            }
        }
    }
    
    // Request the products
    @MainActor
    func requestProducts() async {
        do {
            // request from the app store using the product ids (hardcoded)
            subscriptions = try await Product.products(for: productIds)
        } catch {
            print("Failed product request from app store server: \(error)")
        }
    }
    
    // purchase the product
    func purchase(_ product: Product) async throws -> Transaction? {
        let result = try await product.purchase()
        
        switch result {
        case .success(let verification):
            //Check whether the transaction is verified. If it isn't,
            //this function rethrows the verification error.
            let transaction = try checkVerified(verification)
            
            //The transaction is verified. Deliver content to the user.
            await updateCustomerProductStatus()
            
            //Always finish a transaction.
            await transaction.finish()
            
            return transaction
        case .userCancelled, .pending:
            return nil
        default:
            return nil
        }
    }
    
    /// In paywall order. Weekly is retired and never offered.
    var paywallProducts: [Product] {
        [Self.lifetimeID, Self.yearlyID, Self.monthlyID].compactMap { id in subscriptions.first { $0.id == id } }
    }
    
    @MainActor
    func restorePurchases() async {
        try? await AppStore.sync()
        await updateCustomerProductStatus()
    }
    
    func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        //Check whether the JWS passes StoreKit verification.
        switch result {
        case .unverified:
            //StoreKit parses the JWS, but it fails verification.
            throw StoreError.failedVerification
        case .verified(let safe):
            //The result is verified. Return the unwrapped value.
            return safe
        }
    }
    
    @MainActor
    func updateCustomerProductStatus() async {
        // Collect first, then assign once. Clearing the set mid-refresh briefly locks Pro and remounts
        // ProgressiveTimerView (paywall flash + dial animating from 0 every ~60s poll).
        var next: Set<String> = []

        for await result in Transaction.currentEntitlements {
            do {
                //Check whether the transaction is verified. If it isn't, catch `failedVerification` error.
                let transaction = try checkVerified(result)
                
                switch transaction.productType {
                case .autoRenewable, .nonConsumable:
                    next.insert(transaction.productID)
                default:
                    break
                }
            } catch {
                print("failed updating products")
            }
        }

        if next != purchasedProductIDs {
            purchasedProductIDs = next
        }
    }

    /// Unlocks a product right after a verified purchase,
    /// before Transaction.currentEntitlements reflects the new entitlement.
    @MainActor
    func grantProduct(_ product: Product) {
        purchasedProductIDs.insert(product.id)
    }
}

public enum StoreError: Error {
    case failedVerification
}
