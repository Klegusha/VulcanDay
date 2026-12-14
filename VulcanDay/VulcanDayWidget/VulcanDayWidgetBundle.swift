//
//  VulcanDayWidgetBundle.swift
//  VulcanDayWidget
//
//  Created by tema on 16/11/26.
//

import WidgetKit
import SwiftUI

@main
struct VulcanDayWidgetBundle: WidgetBundle {
    var body: some Widget {
        VulcanDayWidget()
        VulcanDayWidgetControl()
        VulcanDayWidgetLiveActivity()
    }
}
