//
//  VACalendarMonthDelegate.swift
//  ZdravSouz
//
//  Created by Egor Griva on 13.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import Foundation

public protocol VACalendarMonthDelegate: class {
  func monthDidChange(_ currentMonth: Date)
}
