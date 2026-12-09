//
//  selecterdDayViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 06.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Модальный контейнер назначений конкретного календарного дня
class selecterdDayViewController: AppViewController {

    /// День списка; вызывающий календарь задаёт его до загрузки встроенного контроллера
    var day = TrainingDay(date: Date())
    /// Передаёт фиксированный день встроенному списку, чтобы переход через полночь его не менял
    /// - Parameters:
    ///   - segue: Подготавливаемый переход UIKit
    ///   - sender: Модель выбранного назначения или упражнения, когда она нужна следующему экрану
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        super.prepare(for: segue, sender: sender)
        (segue.destination as? TrainingListViewController)?.day = day
    }
    /// Закрывает список выбранного дня и возвращает к календарю
    /// - Parameter sender: Инициатор действия UIKit
    @IBAction func backButton(_ sender: Any) { dismiss(animated: true) }
}
