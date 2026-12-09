//
//  SceneDelegate.swift
//  ZdravSouz
//
//  Created by Egor Griva on 22.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

@available(iOS 13.0, *)
class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let app = UIApplication.shared.delegate as? AppDelegate,
              let root = window?.rootViewController else { return }
        injectDependencies(into: root, services: app.services, router: nil)
        for context in connectionOptions.urlContexts {
            _ = (app.services.notifications as? RemoteNotificationReceiving)?.handleURL(context.url)
        }
    }
    
    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let app = UIApplication.shared.delegate as? AppDelegate else { return }
        for context in URLContexts {
            _ = (app.services.notifications as? RemoteNotificationReceiving)?.handleURL(context.url)
        }
    }
}
