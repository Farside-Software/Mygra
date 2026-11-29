//
//  MigraineEntryView.swift
//  MygraFeatureMigraines
//
//  The new-migraine form. Health and weather are retrieved for the chosen window and
//  attached to the record on save.
//

#if os(iOS)
import SwiftUI
import MygraCore
import MygraDesignSystem
import MygraServices
import MygraFeatureShared

public struct MigraineEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(HealthManager.self) private var healthManager
    @Environment(WeatherManager.self) private var weatherManager
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage(AppStorageKeys.useMetricUnits) private var useMetricUnits: Bool = false

    let onMigraineSaved: (Migraine) -> Void

    @State private var viewModel = ViewModel()
    @State private var layout = LayoutProbe()

    public init(onMigraineSaved: @escaping (Migraine) -> Void) {
        self.onMigraineSaved = onMigraineSaved
    }

    public var body: some View {
        NavigationStack {
            formPanes
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("New Migraine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark", role: .cancel) {
                        Haptics.lightImpact()
                        viewModel.clearStagedIntake()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(viewModel.isOngoing ? "Start" : "Save", systemImage: "checkmark") {
                        Haptics.lightImpact()
                        Task {
                            guard viewModel.validateBeforeSave() else {
                                Haptics.error()
                                return
                            }
                            let migraine = await viewModel.makeMigraine(using: healthManager, weatherManager: weatherManager)
                            Haptics.success()
                            onMigraineSaved(migraine)
                        }
                    }
                    .tint(.mygraBlueInk)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("saveMigraineButton")
                }
            }
        }
        .presentationSizing(.page)
        .containerLayoutProbe { layout = $0 }
        .task {
            viewModel.resetGreeting()
            if viewModel.endDate < viewModel.startDate { viewModel.endDate = viewModel.startDate }
            await refreshRetrieval()
        }
        .alert("Cannot Save", isPresented: $viewModel.showValidationAlert) {
            Button("OK", role: .cancel) { Haptics.error() }
        } message: {
            Text(viewModel.validationMessage)
        }
        .alert("Health Data", isPresented: $viewModel.showHealthInfoAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.healthInfoMessage)
        }
        .presentationDetents([.large])
        .onChange(of: viewModel.startDate) { _, _ in Task { await refreshRetrieval() } }
        .onChange(of: viewModel.isOngoing) { _, _ in Task { await refreshRetrieval() } }
        .onChange(of: viewModel.endDate) { _, _ in
            if !viewModel.isOngoing { Task { await refreshRetrieval() } }
        }
    }

    // MARK: - Layout

    private var isWide: Bool {
        MigraineLayout.isWide(layout, isRegularWidth: horizontalSizeClass == .regular)
    }

    /// One form on the phone and the folded Duo. On the unfolded Duo and on iPad the sheet is
    /// as wide as two phones, so it splits into two independent forms around the hinge:
    /// when and how it felt on the left, what surrounded it on the right.
    @ViewBuilder
    private var formPanes: some View {
        if isWide {
            // The two forms are split at the fold (centre of the window when there is none) with
            // a clear gap there, so no card crosses the hinge.
            let gap = layout.hasFold ? Brand.Space.xxl * 2 : MigraineLayout.columnGap(layout)
            let leading = layout.foldCenterX.map { max($0 - gap / 2, 0) } ?? max(layout.width / 2 - gap / 2, 0)
            FoldSplitLayout(leadingWidth: leading, separatorWidth: gap) {
                Form {
                    greetingRow
                    whenSections
                }
                .formStyle(.grouped)
                Color.clear
                Form {
                    surroundingsSections
                }
                .formStyle(.grouped)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
        } else {
            Form {
                greetingRow
                whenSections
                surroundingsSections
            }
            .formStyle(.grouped)
        }
    }

    private var greetingRow: some View {
        Text(viewModel.greeting.isEmpty ? "We've got you." : viewModel.greeting)
                    .font(.system(.title3, design: .rounded, weight: .medium))
                    .italic()
                    .foregroundStyle(LinearGradient.mygraInkHorizontal)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
    }

    @ViewBuilder
    private var whenSections: some View {
        Section {
            DurationSection(
                startTitle: "Started",
                startDate: $viewModel.startDate,
                isOngoing: $viewModel.isOngoing,
                endDate: $viewModel.endDate,
                showLiveActivityNote: true
            )
        } header: {
            Label("Duration", systemImage: "clock")
        }

        Section {
            healthCapsule
            if let health = healthManager.latestData, viewModel.healthError == nil {
                IntakeSection(
                    baseHealth: health,
                    isEditing: $viewModel.isEditingIntake,
                    additions: $viewModel.additions,
                    onConfirmAdd: {
                        Haptics.success()
                        MygraMotion.withAnimation { viewModel.isEditingIntake = false }
                    },
                    onCancel: { viewModel.clearStagedIntake() }
                )
            }
            weatherCapsule
            if viewModel.didPullWeather, let reading = weatherManager.reading {
                weatherSummary(reading)
            }
        } header: {
            Label("Context", systemImage: "heart.text.square")
        } footer: {
            Text("Health and weather for this time window are attached to the record automatically.")
        }

        Section {
            LevelSlider.pain(level: $viewModel.painLevel)
            LevelSlider.stress(level: $viewModel.stressLevel)
            Toggle(isOn: $viewModel.pinned) {
                Label("Pin this migraine", systemImage: "pin")
            }
            .tint(.yellow)
            .onChange(of: viewModel.pinned) { _, _ in Haptics.lightImpact() }
        } header: {
            Label("Experience", systemImage: "bolt.heart")
        }
    }

    @ViewBuilder
    private var surroundingsSections: some View {
        Section {
            SearchField("Search triggers", text: $viewModel.triggerSearchText)
            TriggerPickerSection(selection: $viewModel.selectedTriggers, searchText: viewModel.triggerSearchText)
            customTriggerEditor
            if viewModel.selectedTriggerCount == 0 {
                Text("No triggers selected").foregroundStyle(.secondary)
            } else {
                Text("\(viewModel.selectedTriggerCount) selected")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .mygraNumericText()
            }
        } header: {
            Label("Possible Triggers", systemImage: "exclamationmark.triangle")
        }

        Section {
            TextEditor(text: $viewModel.foodsText)
                .frame(minHeight: 80)
                .overlay(alignment: .topLeading) {
                    if viewModel.foodsText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        placeholder("List foods eaten around this time (comma or newline separated)")
                    }
                }
        } header: {
            Label("Food Sensitivities", systemImage: "fork.knife")
        }

        Section {
            TextEditor(text: $viewModel.noteText)
                .frame(minHeight: 120)
                .overlay(alignment: .topLeading) {
                    if viewModel.noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        placeholder("Add any details you want to remember")
                    }
                }
        } header: {
            Label("Notes", systemImage: "note.text")
        }
    }

    private func refreshRetrieval() async {
        await viewModel.startHealthFetch(using: healthManager)
        await viewModel.startWeatherFetch(using: weatherManager)
    }

    // MARK: - Capsules

    private var healthCapsule: some View {
        let zeroMetrics = viewModel.zeroIntakeMetrics(in: healthManager.latestData)
        return HStack(spacing: 10) {
            if viewModel.isPullingHealth {
                ProgressView().controlSize(.small)
            } else if viewModel.healthError != nil {
                Image(systemName: "heart.slash").foregroundStyle(.secondary)
            } else if viewModel.healthNotice != nil {
                Image(systemName: "heart.slash").foregroundStyle(.secondary)
            } else if viewModel.didPullHealth {
                if zeroMetrics.isEmpty {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green.gradient)
                } else {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow.gradient)
                }
            }

            Text(viewModel.healthStatusText(latest: healthManager.latestData))
                .foregroundStyle(viewModel.healthError == nil && viewModel.healthNotice == nil ? .primary : .secondary)
                .font(.subheadline)
                .transition(.opacity)
                .mygraAnimation(.easeInOut(duration: 0.2), value: viewModel.startDate)

            Spacer(minLength: 0)

            if !viewModel.isPullingHealth, viewModel.healthNotice == .notConnected {
                Button("Connect") {
                    Haptics.lightImpact()
                    Task {
                        await healthManager.requestAuthorization()
                        await viewModel.startHealthFetch(using: healthManager)
                    }
                }
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.plain)
                .foregroundStyle(.mygraBlueInk)
            } else if !viewModel.isPullingHealth && (viewModel.healthError != nil || !zeroMetrics.isEmpty) {
                Button {
                    viewModel.presentHealthInfo(latest: healthManager.latestData)
                } label: {
                    Image(systemName: "info.circle.fill").foregroundStyle(.yellow.gradient)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Brand.Space.lg)
        .padding(.vertical, Brand.Space.md)
        .background(Capsule().fill(.thinMaterial))
    }

    private var weatherCapsule: some View {
        VStack {
            HStack(spacing: 10) {
                if viewModel.isPullingWeather {
                    ProgressView().controlSize(.small)
                } else if viewModel.didPullWeather {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                } else if viewModel.weatherNeedsLocation {
                    Image(systemName: "location.slash").foregroundStyle(.secondary)
                } else if viewModel.weatherError != nil {
                    Image(systemName: "cloud.slash").foregroundStyle(.secondary)
                }

                Text(viewModel.weatherStatusText())
                    .foregroundStyle((viewModel.didPullWeather || viewModel.showWeatherBackdateAlert) ? .primary : .secondary)
                    .font(.subheadline)
                    .bold(!viewModel.didPullWeather && viewModel.weatherError != nil && !viewModel.weatherNeedsLocation)

                Spacer()
            }

            WeatherAttributionView()
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.top, 2)
                .padding(.leading, 5)
        }
        .padding(.horizontal, Brand.Space.lg)
        .padding(.vertical, Brand.Space.md)
        .background(Capsule().fill(.thinMaterial))
    }

    private func weatherSummary(_ reading: WeatherReading) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                if let location = weatherManager.locationString, !location.isEmpty {
                    Label(location, systemImage: "mappin.and.ellipse")
                }
                Label(reading.formattedTemperature(useMetricUnits: useMetricUnits), systemImage: "thermometer.medium")
                Label(reading.formattedHumidity, systemImage: "humidity.fill")
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                Label(reading.formattedPressure(useMetricUnits: useMetricUnits), systemImage: "gauge.with.dots.needle.bottom.50percent")
                Label(reading.condition.displayName, systemImage: "cloud.sun")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    // MARK: - Custom triggers

    private var customTriggerEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("Add custom trigger", text: $viewModel.customTriggerInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { viewModel.addCustomTrigger() }
                Button {
                    Haptics.lightImpact()
                    viewModel.addCustomTrigger()
                } label: {
                    Image(systemName: "plus.circle.fill")
                }
                .disabled(viewModel.customTriggerInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if !viewModel.customTriggers.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 6)], alignment: .leading, spacing: 6) {
                    ForEach(Array(viewModel.customTriggers.enumerated()), id: \.offset) { index, label in
                        HStack(spacing: 6) {
                            Text(label)
                                .font(.caption)
                                .padding(.vertical, 4)
                                .padding(.leading, 10)
                            Button {
                                Haptics.lightImpact()
                                viewModel.removeCustomTrigger(at: index)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .padding(.trailing, 6)
                        }
                        .background(Capsule().fill(Color.secondary.opacity(0.15)))
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func placeholder(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.top, 8)
            .padding(.leading, 5)
    }
}

#if DEBUG
#Preview("Entry View") {
    MigraineEntryView(onMigraineSaved: { _ in })
        .previewEnvironment()
}
#endif
#endif
