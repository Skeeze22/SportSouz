//
//  mainScreenViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 22.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Экран приветствия перед вводом телефона
class mainScreenViewController: AppViewController {
    /// Начинает вход переходом к экрану телефона
    /// - Parameter sender: Инициатор действия UIKit
    @IBAction func loginButton(_ sender: Any) {
        performSegue(withIdentifier: "enterPhone", sender: nil)
    }
}
