//
//  currentDayViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 06.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Контейнер списка «сегодня» либо выбранного сегодняшнего дня, открытого из календаря
class currentDayViewController: AppViewController {

    /// Зафиксированный день из календаря; nil оставляет дочерний список в режиме «сегодня»
    var day: TrainingDay?
    /// Нужно ли оставлять возврат: true при открытии из календаря, false в основной вкладке
    var showsBackButton = false

    /// Убирает возврат в основной вкладке, сохраняя его у модального списка из календаря
    override func viewDidLoad() {
        super.viewDidLoad()
        if !showsBackButton { (view.subviews.first { $0 is UINavigationBar } as? UINavigationBar)?.topItem?.leftBarButtonItems = nil }
    }
    /// Передаёт исходный день встроенной таблице после внедрения сервисов
    /// - Parameters:
    ///   - segue: Подготавливаемый переход UIKit
    ///   - sender: Модель выбранного назначения или упражнения, когда она нужна следующему экрану
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        super.prepare(for: segue, sender: sender)
        (segue.destination as? TrainingListViewController)?.day = day
    }
    /// Закрывает модальный контейнер списка
    /// - Parameter sender: Инициатор действия UIKit; значение не используется
    @IBAction func backButton(_ sender: Any) { dismiss(animated: true) }
}
