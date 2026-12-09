//
//  AppBootstrap.swift
//  ZdravSouz
//
//  Created by Egor Griva on 27.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit
import Firebase

/// Точка сборки зависимостей приложения на Firebase
enum AppBootstrap {
    /// Конфигурирует Firebase и создаёт адаптеры при запуске приложения
    /// - Returns: Один набор сервисов для дальнейшей передачи всем экранам
    /// - Note: Вызывать один раз на главной очереди из AppDelegate
    static func makeServices() -> AppServices {
        FirebaseApp.configure()
        let profiles = FirebaseProfileRepository()
        return AppServices(authentication: FirebaseAuthenticationService(), profiles: profiles,
                           trainings: FirebaseTrainingRepository(), images: CachedImageRepository(upstream: FirebaseExerciseImageRepository(), validate: { UIImage(data: $0) != nil }),
                           notifications: FirebaseNotificationManager(profiles: profiles), links: ExternalLinkOpener())
    }
}
