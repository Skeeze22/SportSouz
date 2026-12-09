//
//  FirebaseNotificationManager.swift
//  ZdravSouz
//
//  Created by Egor Griva on 16.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit
import UserNotifications
import Firebase

/// Единственный владелец делегатов Firebase Messaging и системных уведомлений
/// Экраны профиля не назначают собственные делегаты
final class FirebaseNotificationManager: NSObject, NotificationManaging, RemoteNotificationReceiving, MessagingDelegate, UNUserNotificationCenterDelegate {
    /// Репозиторий для записи FCM-токена у текущего пользователя
    private let profiles: ProfileRepository
    /// Пользователь для регистрации устройства
    private var userID: String?
    /// Последний полученный FCM-токен
    private var registrationToken: String?
    /// Устанавливает делегаты и регистрируется в APNs без запроса разрешения на показ уведомлений
    /// - Parameter profiles: Репозиторий, в который будет передаваться FCM-токен после привязки пользователя
    init(profiles: ProfileRepository) {
        self.profiles = profiles
        super.init()
        Messaging.messaging().delegate = self
        UNUserNotificationCenter.current().delegate = self
        // Тихая проверка телефона через APNs не требует разрешения на показ уведомлений.
        UIApplication.shared.registerForRemoteNotifications()
    }
    /// Показывает системный запрос только для notDetermined
    /// Для authorized/provisional возвращает разрешение сразу, при остальных известных статусах — отказ
    /// - Parameter completion: Результат на главной очереди; true также инициирует регистрацию в APNs
    func requestPermissionIfNeeded(completion: @escaping (Bool) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            let finish: (Bool) -> Void = { allowed in
                DispatchQueue.main.async {
                    if allowed { UIApplication.shared.registerForRemoteNotifications() }
                    completion(allowed)
                }
            }
            switch settings.authorizationStatus {
            case .notDetermined: center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in finish(granted) }
            case .authorized, .provisional: finish(true)
            default: finish(false)
            }
        }
    }
    /// Меняет владельца устройства и пытается сохранить уже известный токен
    /// - Parameter userID: Идентификатор вошедшего пользователя либо nil, запрещающий дальнейшую запись токена после выхода
    func associateDevice(with userID: String?) { self.userID = userID; uploadTokenIfReady() }
    /// Сохраняет обновлённый токен FCM и отправляет его при наличии пользователя
    /// - Parameters:
    ///   - messaging: Экземпляр SDK, доставивший событие
    ///   - fcmToken: Новый строковый токен регистрации Firebase Messaging
    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String) {
        registrationToken = fcmToken
        uploadTokenIfReady()
    }
    /// Записывает FCM-токен только при наличии пользователя и токена
    /// Результат записи здесь не обрабатывается
    private func uploadTokenIfReady() {
        guard let userID = userID, let token = registrationToken else { return }
        profiles.registerDevice(userID: userID, token: token) { _ in }
    }
    /// Передаёт APNs-токен в Messaging и Auth для ручной интеграции без swizzling
    /// - Parameter deviceToken: Бинарный APNs-токен от системного делегата приложения
    func didRegister(deviceToken: Data) {
        Messaging.messaging().apnsToken = deviceToken
        Auth.auth().setAPNSToken(deviceToken, type: .unknown)
    }
    /// Передаёт уведомление в Firebase Auth для проверки телефона
    /// - Parameter notification: Системная полезная нагрузка уведомления
    /// - Returns: Признак того, что Auth обработал уведомление
    func handleNotification(_ notification: [AnyHashable: Any]) -> Bool { Auth.auth().canHandleNotification(notification) }
    /// Передаёт обратный URL в Firebase Auth
    /// - Parameter url: URL, открывший приложение
    /// - Returns: Признак того, что Auth обработал URL
    func handleURL(_ url: URL) -> Bool { Auth.auth().canHandle(url) }
}
