//
//  ReplacePumpView.swift
//  InsulinDeliveryLoopKit
//
//  Created by Nathaniel Hamming on 2025-08-01.
//  Copyright © 2025 Tidepool Project. All rights reserved.
//

import SwiftUI
import LoopKitUI
import InsulinDeliveryLoopKit

struct ReplaceComponentsView: View {
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    @Environment(\.guidanceColors) var guidanceColors
    @Environment(\.insulinTintColor) var insulinTintColor

    @ObservedObject var viewModel: WorkflowViewModel

    @State private var unpairingPump = false
    @State private var alertIsPresented = false
    @State private var error: Error?

    private var communicationInProgress: Bool {
        unpairingPump
    }

    var body: some View {
        replacePump
            .actionAreaInset(inlineAtAccessibilitySizes: true) { replaceButton }
            .alert(isPresented: $alertIsPresented, content: { alert(error: error) })
            .navigationBarBackButtonHidden(communicationInProgress)
            .navigationBarTitleDisplayMode(.inline)
    }
    
    private var replacePump: some View {
        RoundedCardScrollView(title: LocalizedString("Replace Pump", comment: "Title for replace pump page"))
        {
            instructions
        }
    }

    private var instructions: some View {
        VStack(alignment: .leading, spacing: 7) {
            FixedHeightText(LocalizedString("Are you sure you want to replace your pump? This action cannot be taken back.", comment: "Description for replacing pump"))
        }
    }
    
    private var replaceButton: some View {
        Button(action: replaceTapped) {
            Text(replaceButtonText)
        }
        .buttonStyle(ActionButtonStyle())
        .disabled(disableReplaceButton)
    }

    private var disableReplaceButton: Bool {
        communicationInProgress
    }

    private func replaceTapped() {
        unpairingPump = true
        viewModel.replacePumpSelected { error in
            unpairingPump = false
            if let error {
                self.error = error
                alertIsPresented = true
            }
        }
    }

    private var replaceButtonText: String {
        if unpairingPump {
            return LocalizedString("Disconnecting Pump...", comment: "Button label while the current pump is being unpaired for replacement")
        }
        return LocalizedString("Start Pump Replacement", comment: "Button label for replacing the selected system component")
    }

    private func alert(error: Error?) -> SwiftUI.Alert {
        let explanation = LocalizedString("The pump could not be reset. You can continue replacing it, but the old pump will keep its pairing and must be reset before it can be used again.", comment: "Alert message when the current pump could not be unpaired for replacement")
        let message = [error?.localizedDescription, explanation].compactMap { $0 }.joined(separator: "\n\n")
        return Alert(
            title: FrameworkLocalizedText("Failed to Disconnect Pump", comment: "Alert title when the current pump could not be unpaired for replacement"),
            message: Text(message),
            primaryButton: .destructive(FrameworkLocalizedText("Continue Without Reset", comment: "Alert button to replace the pump without resetting the current one")) {
                viewModel.replacePumpWithoutReset()
            },
            secondaryButton: .cancel()
        )
    }
}

struct ReplaceComponentsView_Previews: PreviewProvider {
    static var previews: some View {
        let pumpManagerState = InsulinDeliveryPumpManagerState.forPreviewsAndTests
        let pumpManager = InsulinDeliveryPumpManager(state: pumpManagerState)
        let viewModel = WorkflowViewModel(pumpWorkflowHelper: pumpManager,
                                          navigator: MockNavigator(), supportedInsulinTypes: [.novolog, .humalog, .apidra])
        return ReplaceComponentsView(viewModel: viewModel)
    }
}
