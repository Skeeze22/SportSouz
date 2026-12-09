//
//  TabBarrViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 31.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Контейнер рабочих вкладок, передающий каждой общий набор зависимостей
class TabBarrViewController: UITabBarController, AppDependencyReceiving {
    /// Общие сервисы; должны быть внедрены до загрузки вкладок
    var services: AppServices!
    /// Слабая ссылка на маршрутизатор сессии
    weak var router: AppRouting?

    /// Внедряет сервисы и маршрутизатор во все созданные дочерние вкладки
    override func viewDidLoad() {
        super.viewDidLoad()
        children.forEach { injectDependencies(into: $0, services: services, router: router) }
    }
}
