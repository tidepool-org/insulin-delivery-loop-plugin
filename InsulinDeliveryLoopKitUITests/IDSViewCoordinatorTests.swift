//
//  IDSViewCoordinatorTests.swift
//  InsulinDeliveryLoopKitUITests
//
//  Created by Nathaniel Hamming on 2020-04-30.
//  Copyright © 2025 Tidepool Project. All rights reserved.
//

import XCTest
import SwiftUI
import LoopKit
import LoopKitUI
import InsulinDeliveryServiceKit
import BluetoothCommonKit
@testable import InsulinDeliveryLoopKit
@testable import InsulinDeliveryLoopKitUI

@MainActor
class IDSViewCoordinatorTests: XCTestCase {

    private let loopColorPalette = LoopUIColorPalette(guidanceColors: GuidanceColors(acceptable: .primary, warning: .yellow, critical: .red),
                                                      carbTintColor: .green,
                                                      glucoseTintColor: .purple,
                                                      insulinTintColor: .orange,
                                                      loopStatusColorPalette: StateColorPalette(unknown: .gray, normal: .blue, warning: .orange, error: .red),
                                                      chartColorPalette: ChartColorPalette(axisLine: .black, axisLabel: .black, grid: .gray, presetTint: .systemIndigo, glucoseTint: .purple, insulinTint: .orange, carbTint: .green))
    private var viewCoordinator: IDSViewCoordinator!
    private var didCreatePumpManager: Bool { didCreatePumpManagerCount > 0 }
    private var didCreatePumpManagerCount = 0
    private var didOnboardPumpManager = false
    
    private var securityManagerTestingDelegate = SecurityManagerTestingDelegate()

    private func setUpViewCoordinator() {
        securityManagerTestingDelegate.sharedKeyData = Data(hexadecimalString: "000102030405060708090a0b0c0d0e0f")!
        let securityManager = SecurityManager()
        securityManager.delegate = securityManagerTestingDelegate
        let bluetoothManager = BluetoothManager(peripheralConfiguration: .insulinDeliveryServiceConfiguration, servicesToDiscover: [InsulinDeliveryCharacteristicUUID.service.cbUUID], restoreOptions: nil)
        bluetoothManager.peripheralManager = PeripheralManager()

        let pumpManagerState = InsulinDeliveryPumpManagerState.forPreviewsAndTests
        let pump = InsulinDeliveryPump(bluetoothManager: bluetoothManager,
                                       bolusManager: BolusManager(),
                                       basalManager: BasalManager(),
                                       pumpHistoryEventManager: PumpHistoryEventManager(),
                                       securityManager: securityManager,
                                       acControlPoint: ACControlPointDataHandler(securityManager: securityManager, maxRequestSize: 19),
                                       acData: ACDataDataHandler(securityManager: securityManager, maxRequestSize: 19),
                                       state: pumpManagerState.pumpState)
        let pumpManager = InsulinDeliveryPumpManager(state: pumpManagerState, pump: pump)

        viewCoordinator = IDSViewCoordinator(
            pumpManager: pumpManager,
            colorPalette: loopColorPalette,
            allowedInsulinTypes: [.novolog, .humalog, .fiasp],
            allowDebugFeatures: false,
        )
        viewCoordinator.basalSchedule = BasalRateSchedule(dailyItems: [RepeatingScheduleValue(startTime: 0, value: 1)])
        viewCoordinator.maxBolusUnits = 10.0
        viewCoordinator.workflowViewModel = WorkflowViewModel(pumpWorkflowHelper: pumpManager,
                                                              navigator: viewCoordinator,
                                                              supportedInsulinTypes: [.humalog, .novolog, .fiasp],
                                                              workflowStepCompletionHandler: { })
        viewCoordinator.pumpManagerOnboardingDelegate = self
    }

    func testIDSScreenSetupNextReplacementWorkflow() throws {
        XCTAssertNil(IDSScreen.attachPump.setupNext(workflowType: .replacement))
        XCTAssertEqual(IDSScreen.connectToPump.setupNext(workflowType: .replacement), .primeReservoir)
        XCTAssertEqual(IDSScreen.primeReservoir.setupNext(workflowType: .replacement), .attachPump)
        XCTAssertEqual(IDSScreen.selectPump.setupNext(workflowType: .replacement), .reservoirFill)
        XCTAssertEqual(IDSScreen.reservoirFill.setupNext(workflowType: .replacement), .pumpKeyEntryManual)
        XCTAssertEqual(IDSScreen.pumpKeyEntryManual.setupNext(workflowType: .replacement), .connectToPump)
        XCTAssertNil(IDSScreen.settings.setupNext(workflowType: .replacement))
    }

    func testIDSScreenSetupNextOnboardingWorkflow() throws {
        XCTAssertEqual(IDSScreen.selectPump.setupNext(workflowType: .onboarding), .reservoirFill)
        XCTAssertEqual(IDSScreen.reservoirFill.setupNext(workflowType: .onboarding), .pumpKeyEntryManual)
        XCTAssertEqual(IDSScreen.pumpKeyEntryManual.setupNext(workflowType: .onboarding), .connectToPump)
        XCTAssertEqual(IDSScreen.connectToPump.setupNext(workflowType: .onboarding), .primeReservoir)
        XCTAssertEqual(IDSScreen.primeReservoir.setupNext(workflowType: .onboarding), .attachPump)
        XCTAssertNil(IDSScreen.attachPump.setupNext(workflowType: .onboarding))
    }

    func testIDSScreenMilestoneProgressScreen() throws {
        XCTAssertTrue(IDSScreen.attachPump.isMilestoneProgressScreen(workflowType: .replacement))
        XCTAssertFalse(IDSScreen.connectToPump.isMilestoneProgressScreen(workflowType: .onboarding))
        XCTAssertTrue(IDSScreen.primeReservoir.isMilestoneProgressScreen(workflowType: .onboarding))
        XCTAssertFalse(IDSScreen.selectPump.isMilestoneProgressScreen(workflowType: .onboarding))
        XCTAssertFalse(IDSScreen.settings.isMilestoneProgressScreen(workflowType: .onboarding))
    }

    func testStartOnboardingScreen() throws {
        XCTAssertEqual(IDSScreen.startOnboardingScreen, IDSScreen.selectPump)
    }

    func testSettingScreen() throws {
        XCTAssertEqual(IDSScreen.settingsScreen, IDSScreen.settings)
    }
    
    func testStartOnboarding() throws {
        setUpViewCoordinator()
        XCTAssertFalse(didCreatePumpManager)
        viewCoordinator.viewWillAppear(false)
        XCTAssertTrue(didCreatePumpManager)
    }

    func testStartOnboardingWithUnsupportedBasalRateReportsPumpManagerCreated() throws {
        setUpViewCoordinator()
        let unsupportedRate = 0.125
        XCTAssertFalse(InsulinDeliveryPumpManager.supportedBasalRates.contains(unsupportedRate))
        viewCoordinator.basalSchedule = BasalRateSchedule(dailyItems: [RepeatingScheduleValue(startTime: 0, value: unsupportedRate)])
        XCTAssertFalse(didCreatePumpManager)

        viewCoordinator.viewWillAppear(false)

        // Loop must hold the pump manager before the basal editor saves through its delegate
        XCTAssertEqual(viewCoordinator.screenStack, [.basalRateScheduleEditorScreen])
        XCTAssertTrue(didCreatePumpManager)
    }

    func testPumpManagerCreatedIsReportedOnce() throws {
        setUpViewCoordinator()
        viewCoordinator.basalSchedule = BasalRateSchedule(dailyItems: [RepeatingScheduleValue(startTime: 0, value: 0.125)])
        viewCoordinator.viewWillAppear(false)
        XCTAssertEqual(didCreatePumpManagerCount, 1)

        viewCoordinator.navigateTo(.startOnboardingScreen)
        XCTAssertEqual(didCreatePumpManagerCount, 1)
    }

    func testViewControllerForScreenSetupFlow() throws {
        setUpViewCoordinator()
        viewCoordinator.navigateTo(.selectPump)
        XCTAssertEqual(viewCoordinator.currentScreen, .selectPump)
        XCTAssertEqual(viewCoordinator.screenStack, [.selectPump])
        
        viewCoordinator.navigateTo(try XCTUnwrap(viewCoordinator.currentScreen.setupNext(workflowType: .replacement)))
        XCTAssertEqual(viewCoordinator.currentScreen, .reservoirFill)
        XCTAssertEqual(viewCoordinator.screenStack, [.selectPump, .reservoirFill])
        
        viewCoordinator.navigateTo(try XCTUnwrap(viewCoordinator.currentScreen.setupNext(workflowType: .replacement)))
        XCTAssertEqual(viewCoordinator.currentScreen, .pumpKeyEntryManual)
        XCTAssertEqual(viewCoordinator.screenStack, [.selectPump, .reservoirFill, .pumpKeyEntryManual])
        
        viewCoordinator.navigateTo(try XCTUnwrap(viewCoordinator.currentScreen.setupNext(workflowType: .replacement)))
        XCTAssertEqual(viewCoordinator.currentScreen, .connectToPump)
        XCTAssertEqual(viewCoordinator.screenStack, [.selectPump, .reservoirFill, .pumpKeyEntryManual, .connectToPump])
        
        viewCoordinator.navigateTo(try XCTUnwrap(viewCoordinator.currentScreen.setupNext(workflowType: .replacement)))
        XCTAssertEqual(viewCoordinator.currentScreen, .primeReservoir)
        XCTAssertEqual(viewCoordinator.screenStack, [.selectPump, .reservoirFill, .pumpKeyEntryManual, .connectToPump, .primeReservoir])
        
        viewCoordinator.navigateTo(try XCTUnwrap(viewCoordinator.currentScreen.setupNext(workflowType: .replacement)))
        XCTAssertEqual(viewCoordinator.currentScreen, .attachPump)
        XCTAssertEqual(viewCoordinator.screenStack, [.selectPump, .reservoirFill, .pumpKeyEntryManual, .connectToPump, .primeReservoir, .attachPump])
    }
    
    func testPopToRoot() throws {
        setUpViewCoordinator()

        viewCoordinator.navigateTo(.selectPump)
        viewCoordinator.navigateTo(.primeReservoir)
        viewCoordinator.navigateTo(.attachPump)
        
        viewCoordinator.popToRoot()
        XCTAssertEqual(viewCoordinator.currentScreen, .selectPump)
    }
    
    func testNavigateToPrevious() throws {
        setUpViewCoordinator()

        viewCoordinator.navigateTo(.selectPump)
        viewCoordinator.navigateTo(.attachPump)
        
        viewCoordinator.navigateToPrevious()
        XCTAssertEqual(viewCoordinator.currentScreen, .selectPump)
    }

    func testReplaceCurrentScreen() throws {
        setUpViewCoordinator()
        viewCoordinator.navigateTo(.selectPump)
        XCTAssertEqual(viewCoordinator.currentScreen, .selectPump)
        viewCoordinator.replaceCurrentScreen(with: .connectToPump)
        XCTAssertEqual(viewCoordinator.currentScreen, .connectToPump)
        XCTAssertEqual(viewCoordinator.screenStack, [.connectToPump])
    }
}

extension IDSViewCoordinatorTests: PumpManagerOnboardingDelegate {
    func pumpManagerOnboarding(didCreatePumpManager pumpManager: PumpManagerUI) {
        didCreatePumpManagerCount += 1
    }
    
    func pumpManagerOnboarding(didOnboardPumpManager pumpManager: PumpManagerUI) {
        didOnboardPumpManager = true
    }

    func pumpManagerOnboarding(didPauseOnboarding pumpManager: PumpManagerUI) {
    }
}
