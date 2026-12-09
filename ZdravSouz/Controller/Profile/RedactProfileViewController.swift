//
//  RedactProfileViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 03.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Storyboard-класс редактирования уже существующего профиля.
class RedactProfileViewController: ProfileFormViewController {
    /// Включает обязательное начальное чтение и частичное обновление вместо регистрации.
    override var isEditingExistingProfile: Bool { true }
}
