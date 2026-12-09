// swift-tools-version:5.5

//
//  Package.swift
//  ZdravSouzCore
//
//  Created by Egor Griva on 21.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import PackageDescription

// The same Foundation sources are compiled into the app and independently tested here.
let package = Package(
    name: "ZdravSouzCore",
    platforms: [.iOS(.v15), .macOS(.v10_13)],
    products: [.library(name: "ZdravSouzCore", targets: ["ZdravSouzCore"])],
    targets: [
        .target(name: "ZdravSouzCore", path: "ZdravSouz/Model/Core"),
        .testTarget(name: "ZdravSouzCoreTests", dependencies: ["ZdravSouzCore"], path: "Tests/ZdravSouzCoreTests")
    ]
)
