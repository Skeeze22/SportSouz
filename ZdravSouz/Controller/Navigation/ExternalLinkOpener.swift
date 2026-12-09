//
//  ExternalLinkOpener.swift
//  ZdravSouz
//
//  Created by Egor Griva on 08.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Открывает фиксированные адреса через UIApplication
final class ExternalLinkOpener: ExternalLinkOpening {
    /// Находит адрес направления и передаёт его системе без ожидания результата открытия
    /// - Parameter destination: ВКонтакте, Instagram или радио
    func open(_ destination: ExternalDestination) {
        let address: String
        switch destination {
        case .vk: address = "https://vk.com/public184160402"
        case .instagram: address = "https://instagram.com/zdravsoyuz"
        case .radio: address = "https://www.radiorecord.ru"
        }
        guard let url = URL(string: address) else { return }
        UIApplication.shared.open(url)
    }
}
