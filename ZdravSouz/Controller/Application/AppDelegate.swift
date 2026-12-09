//
//  AppDelegate.swift
//  ZdravSouz
//
//  Created by Egor Griva on 22.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {
    /// Окно приложения для жизненного цикла без UIScene на iOS 12
    var window: UIWindow?
    /// Созданные при запуске сервисы, общие для экранов и сцен
    private(set) var services: AppServices!

    /// Создаёт зависимости и внедряет их в корневой экран старого оконного жизненного цикла
    /// - Parameters:
    ///   - application: Запускаемое приложение
    ///   - launchOptions: Системный контекст запуска; здесь не используется
    ///
    /// - Returns: true после настройки сервисов
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        services = AppBootstrap.makeServices()
        if let root = window?.rootViewController { injectDependencies(into: root, services: services, router: nil) }
        return true
    }
    /// Перенаправляет успешную регистрацию APNs в адаптер
    /// - Parameters:
    ///   - application: Приложение, получившее токен
    ///   - deviceToken: Бинарный APNs-токен устройства
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        (services.notifications as? RemoteNotificationReceiving)?.didRegister(deviceToken: deviceToken)
    }
    /// Передаёт push в адаптер проверки телефона и завершает фоновую обработку
    /// - Parameters:
    ///   - application: Приложение, получившее уведомление
    ///   - userInfo: Полезная нагрузка уведомления
    ///   - completionHandler: Вызывается с noData: отдельной фоновой загрузки здесь нет
    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any], fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        _ = (services.notifications as? RemoteNotificationReceiving)?.handleNotification(userInfo)
        completionHandler(.noData)
    }
    /// Передаёт URL обратного вызова адаптеру авторизации
    /// - Parameters:
    ///   - app: Приложение, открывшее URL
    ///   - url: Входящий URL
    ///   - options: Системные параметры открытия; здесь не используются
    /// - Returns: true, если адаптер распознал URL; false при отсутствии обработчика
    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        (services.notifications as? RemoteNotificationReceiving)?.handleURL(url) ?? false
    }
    /// Выбирает стандартную конфигурацию новой UIScene
    /// - Parameters:
    ///   - application: Приложение, создающее сцену
    ///   - connectingSceneSession: Сессия, роль которой сохраняется в конфигурации
    ///   - options: Контекст подключения; здесь не используется
    /// - Returns: Конфигурация Default Configuration с ролью подключаемой сессии
    @available(iOS 13.0, *)
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }
}
