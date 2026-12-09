//
//  VADay.swift
//  ZdravSouz
//
//  Created by Egor Griva on 10.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import Foundation

@objc
public enum VADayState: Int {
    case out, selected, available, unavailable
}

@objc
public enum VADayShape: Int {
    case square, circle
}


class VADay {
    
    let date: Date
    var stateChanged: ((VADayState) -> Void)?

    let calendar: Calendar

    var reverseSelectionState: VADayState {
        return state == .available ? .selected : .available
    }

    
    var isSelectable: Bool {
        return state == .selected || state == .available
    }
    
    var state: VADayState {
        didSet {
            stateChanged?(state)
        }
    }

    
    init(date: Date, state: VADayState, calendar: Calendar) {
        self.date = date
        self.state = state
        self.calendar = calendar
    }
    
    func dateInDay(_ date: Date) -> Bool {
        return calendar.isDate(date, equalTo: self.date, toGranularity: .day)
    }
    
    func setSelectionState(_ state: VADayState) {
        guard state == reverseSelectionState && isSelectable else { return }
        
        self.state = state
    }
    

    
}

extension VADay: Equatable {
    
    static func ==(lhs: VADay, rhs: VADay) -> Bool {
        return lhs.dateInDay(rhs.date)
    }
    
}
