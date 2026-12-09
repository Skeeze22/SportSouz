//
//  L10n.swift
//  ZdravSouz
//
//  Created by Egor Griva on 17.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import Foundation

/// Получает строки из ресурсов приложения
enum L10n {
    /// Находит перевод в таблице Localizable основного bundle.
    ///
    /// - Parameter key: Стабильный исходный ключ пользовательской строки.
    ///
    /// - Returns: Перевод либо сам ключ, если перевод отсутствует.
    static func text(_ key: String) -> String { NSLocalizedString(key, comment: "") }
    /// Локализует шаблон и подставляет аргументы с текущей локалью
    ///
    /// - Parameters:
    ///   - key: Ключ шаблона с printf-совместимыми спецификаторами
    ///   - arguments: Аргументы в порядке спецификаторов шаблона
    ///
    /// - Returns: Готовый пользовательский текст
    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: text(key), locale: Locale.current, arguments: arguments)
    }
}
