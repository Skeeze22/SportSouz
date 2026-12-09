//
//  AppServices.swift
//  ZdravSouz
//
//  Created by Egor Griva on 27.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import Foundation

/// Управляет разрешением уведомлений и связью устройства с текущим пользователем
protocol NotificationManaging: AnyObject {
    /// Проверяет разрешение и при необходимости запрашивает его у пользователя
    /// - Parameter completion: Получает true, если уведомления разрешены
    func requestPermissionIfNeeded(completion: @escaping (Bool) -> Void)
    /// Меняет пользователя, для которого можно регистрировать токен устройства
    /// - Parameter userID: Идентификатор текущего пользователя либо nil после выхода
    func associateDevice(with userID: String?)
}

/// Поддерживаемые внешние страницы клуба и радио
enum ExternalDestination { case vk, instagram, radio }
/// Изолирует открытие внешнего приложения от контроллеров
protocol ExternalLinkOpening {
    /// Передаёт поддерживаемое направление обработчику внешних ссылок
    /// - Parameter destination: Страница, которую выбрал пользователь
    func open(_ destination: ExternalDestination)
}
/// Зависимости приложения, созданные один раз и передаваемые всем экранам
struct AppServices {
    /// Авторизация и текущая сессия
    let authentication: AuthenticationService
    /// Чтение и сохранение профилей и данных тренера
    let profiles: ProfileRepository
    /// Расписание, справочник упражнений и сохранение комментариев
    let trainings: TrainingRepository
    /// Источник иллюстраций с кэшем и явной отменой
    let images: ExerciseImageRepository
    /// Разрешения уведомлений и связь устройства с пользователем
    let notifications: NotificationManaging
    /// Обработчик поддерживаемых внешних ссылок
    let links: ExternalLinkOpening
}

/// Принимает системные события APNs и URL, необходимые для проверки телефона Firebase Auth
protocol RemoteNotificationReceiving {
    /// Передаёт бинарный APNs-токен SDK уведомлений и телефонной авторизации
    /// - Parameter deviceToken: Токен устройства, полученный от UIApplicationDelegate; это не FCM-токен
    func didRegister(deviceToken: Data)
    /// Предлагает SDK авторизации обработать входящее уведомление
    /// - Parameter notification: Полезная нагрузка системного уведомления
    /// - Returns: true, если уведомление обработано как часть проверки телефона
    func handleNotification(_ notification: [AnyHashable: Any]) -> Bool
    /// Предлагает SDK авторизации обработать URL обратного вызова
    /// - Parameter url: URL, который система передала приложению
    /// - Returns: true, если URL относится к проверке телефона и принят SDK
    func handleURL(_ url: URL) -> Bool
}
