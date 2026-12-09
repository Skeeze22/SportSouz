//
//  UIRegressionTests.swift
//  ZdravSouzTests
//
//  Created by Egor Griva on 20.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import XCTest
import UIKit
@testable import ZdravSouz

final class UIRegressionTests: XCTestCase {
    private var host: UIViewController!
    private var window: UIWindow!

    override func setUp() {
        super.setUp()
        host = UIViewController()
        window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = host
        window.makeKeyAndVisible()
    }
    override func tearDown() {
        window.isHidden = true
        window = nil
        host = nil
        super.tearDown()
    }
    private func mount(_ controller: UIViewController, width: CGFloat = 320, largeText: Bool = false) {
        host.addChild(controller)
        host.setOverrideTraitCollection(UITraitCollection(traitsFrom: [
            UITraitCollection(preferredContentSizeCategory: largeText ? .accessibilityExtraExtraExtraLarge : .large),
            UITraitCollection(horizontalSizeClass: width < 600 ? .compact : .regular)
        ]), forChild: controller)
        host.view.addSubview(controller.view)
        controller.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            controller.view.topAnchor.constraint(equalTo: host.view.safeAreaLayoutGuide.topAnchor),
            controller.view.leadingAnchor.constraint(equalTo: host.view.leadingAnchor),
            controller.view.widthAnchor.constraint(equalToConstant: width),
            controller.view.heightAnchor.constraint(equalToConstant: 568)
        ])
        controller.didMove(toParent: host)
        settle()
    }
    private func settle() {
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        host.view.layoutIfNeeded()
    }
    private func descendants<T: UIView>(_ root: UIView, _ type: T.Type) -> [T] {
        ((root as? T).map { [$0] } ?? []) + root.subviews.flatMap { descendants($0, type) }
    }
    private func screen(_ identifier: String) -> UIViewController {
        let controller = UIStoryboard(name: "Main", bundle: .main).instantiateViewController(withIdentifier: identifier)
        injectDependencies(into: controller, services: .testing(), router: nil)
        return controller
    }
    func testRegistrationAtNarrowAndWideWidthsWithLargestText() {
        for width: CGFloat in [320, 600, 834] {
            let controller = screen("RegistrationScreen")
            mount(controller, width: width, largeText: true)
            let button = descendants(controller.view, PrimaryButton.self).first!
            XCTAssertGreaterThanOrEqual(button.bounds.width, min(240, width - 40), "Collapsed form at width \(width)")
            XCTAssertLessThanOrEqual(button.bounds.width, width)
            XCTAssertGreaterThan(button.titleLabel!.font.pointSize, 26)
            XCTAssertGreaterThanOrEqual(button.bounds.height, 44)
            XCTAssertGreaterThanOrEqual(button.titleLabel!.frame.minY, -1)
            XCTAssertLessThanOrEqual(button.titleLabel!.frame.maxY, button.bounds.height + 1)
            XCTAssertTrue(descendants(controller.view, StyledTextField.self).allSatisfy { $0.bounds.width >= min(240, width - 40) })
            controller.willMove(toParent: nil)
            controller.view.removeFromSuperview()
            controller.removeFromParent()
        }
    }
    func testAuthButtonsFitAtPhoneWidthWithLargeText() {
        for id in ["LoginScreen", "PhoneScreen", "CodeScreen"] {
            let controller = screen(id)
            mount(controller, largeText: true)
            let button = descendants(controller.view, PrimaryButton.self).first!
            XCTAssertGreaterThanOrEqual(button.bounds.width, 240, id)
            let logo = UIImage(named: id == "LoginScreen" ? "image 1" : "smallImage")!
            XCTAssertTrue(descendants(controller.view, UIImageView.self).contains { $0.image?.pngData() == logo.pngData() && !$0.isDescendant(of: button) }, "Auth illustration was replaced by an internal control image: \(id)")
            XCTAssertGreaterThan(button.titleLabel!.font.pointSize, 26, id)
            XCTAssertLessThanOrEqual(button.titleLabel!.frame.maxY, button.bounds.height + 1, id)
            controller.willMove(toParent: nil)
            controller.view.removeFromSuperview()
            controller.removeFromParent()
        }
    }

    func testProfileDoesNotInheritSpinnerWidth() {
        let workspace = screen("Workspace") as! UITabBarController
        let profile = workspace.viewControllers!.first!
        profile.removeFromParent()
        mount(profile, width: 320)
        let buttons = descendants(profile.view, PrimaryButton.self).filter { ["Редактировать", "Выход"].contains($0.title(for: .normal) ?? "") }
        XCTAssertEqual(buttons.count, 2)
        XCTAssertTrue(buttons.allSatisfy { $0.bounds.width >= 240 })
        let social = descendants(profile.view, UIButton.self).filter { $0.accessibilityLabel == "ВКонтакте" }
        XCTAssertEqual(social.count, 1)
    }
    func testAllEditableAndInstructionScreensHaveConnectedOutlets() {
        for id in ["PhoneScreen", "CodeScreen", "ProfileEditor", "TrainingDetails", "ExerciseInstructions", "ExerciseInstructionsCalendar"] {
            let controller = screen(id)
            if let details = controller as? trainingFullViewController {
                details.item = ScheduledExercise(day: TrainingDay(date: Date()), exercise: Exercise(id: "walk", name: "Ходьба", details: "Описание"), assignment: "10 минут", comment: "Готово", position: 0)
            }
            if let instructions = controller as? trainingInstructionViewController { instructions.exercise = Exercise(id: "walk", name: "Ходьба", details: "Описание") }
            controller.loadViewIfNeeded()
            XCTAssertFalse(controller.view.subviews.isEmpty, id)
        }
    }
    func testCalendarKeepsVisibleMonthWhenResized() {
        let workspace = screen("Workspace") as! UITabBarController
        let calendar = workspace.viewControllers![2]
        calendar.removeFromParent()
        mount(calendar, width: 320)
        let header = descendants(calendar.view, VAMonthHeaderView.self).first!
        let next = descendants(header, UIButton.self).first { $0.accessibilityLabel == "Следующий месяц" }!
        next.sendActions(for: .touchUpInside)
        let displayedMonth = descendants(header, UILabel.self).first!.text
        XCTAssertNotNil(displayedMonth)
        let width = calendar.view.constraints.first { $0.firstAttribute == .width && $0.secondItem == nil }!
        width.constant = 600
        settle()
        XCTAssertEqual(descendants(header, UILabel.self).first!.text, displayedMonth)
        let grid = descendants(calendar.view, VACalendarView.self).first!
        XCTAssertGreaterThan(grid.bounds.width, 500)
    }

    func testCalendarRetryReceivesTouchesAboveMonthViewsAfterResize() {
        let backend = UIAuditBackend()
        backend.trainingOutcome = .error
        let controller = auditScreen("calendar", backend: backend)
        mount(controller)
        let retry = descendants(controller.view, PrimaryButton.self).first!
        let width = controller.view.constraints.first { $0.firstAttribute == .width && $0.secondItem == nil }!
        for size: CGFloat in [320, 600, 320] {
            width.constant = size
            settle()
            let point = retry.convert(CGPoint(x: retry.bounds.midX, y: retry.bounds.midY), to: window)
            let hit = window.hitTest(point, with: nil)
            XCTAssertTrue(hit === retry || hit?.isDescendant(of: retry) == true, "Calendar intercepts retry at width \(size)")
        }
    }

    func testCompletedRowHasTextAndAccessibleActivation() {
        let calendarList = screen("CalendarTrainingListScreen") as! TrainingListViewController
        calendarList.loadViewIfNeeded()
        XCTAssertTrue(calendarList.tableView.allowsSelection)
        let controller = screen("TrainingListScreen") as! TrainingListViewController
        controller.loadViewIfNeeded()
        let cell = controller.tableView.dequeueReusableCell(withIdentifier: "trainingCell") as! TrainingTableViewCell
        var opened = false
        var instructions = false
        let exercise = Exercise(id: "walk", name: "Ходьба", details: "Описание")
        let item = ScheduledExercise(day: TrainingDay(date: Date()), exercise: exercise, assignment: "10 минут", comment: "Готово", position: 0)
        cell.configure(item, onOpen: { opened = true }, onInfo: { instructions = true })
        let summary = cell.accessibilityElements!.first as! UIView
        XCTAssertTrue(summary.accessibilityLabel!.contains("Выполнено"))
        XCTAssertTrue(summary.accessibilityActivate())
        XCTAssertTrue(opened)
        cell.inform_full.sendActions(for: .touchUpInside)
        XCTAssertTrue(instructions)
        cell.prepareForReuse()
        XCTAssertFalse(cell.background.isCompleted)
        XCTAssertNil(summary.accessibilityLabel)
    }

    func testLongErrorCanScrollToRetryWithLargeText() {
        let controller = UIViewController()
        let status = RequestStatusView()
        controller.view.addSubview(status)
        status.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            status.leadingAnchor.constraint(equalTo: controller.view.leadingAnchor), status.trailingAnchor.constraint(equalTo: controller.view.trailingAnchor),
            status.topAnchor.constraint(equalTo: controller.view.topAnchor), status.heightAnchor.constraint(equalToConstant: 200)
        ])
        var retried = false
        status.onRetry = { retried = true }
        status.render(.error, message: String(repeating: "Нет соединения. ", count: 20))
        mount(controller, largeText: true)
        let scroll = descendants(status, UIScrollView.self).first!
        XCTAssertGreaterThan(scroll.contentSize.height, scroll.bounds.height)
        let retry = descendants(status, PrimaryButton.self).first!
        XCTAssertGreaterThanOrEqual(retry.bounds.height, 44)
        retry.sendActions(for: .touchUpInside)
        XCTAssertTrue(retried)
    }

    func testCheckboxActivationAndDisabledState() {
        let checkbox = Checkbox()
        checkbox.accessibilityLabel = "Мужчина"
        XCTAssertTrue(checkbox.accessibilityActivate())
        XCTAssertTrue(checkbox.isChecked)
        XCTAssertTrue(checkbox.accessibilityTraits.contains(.selected))
        checkbox.isEnabled = false
        XCTAssertFalse(checkbox.accessibilityActivate())
        XCTAssertTrue(checkbox.isChecked)
        XCTAssertTrue(checkbox.accessibilityTraits.contains(.notEnabled))
    }
    func testKeyboardInsetsAndFocusOnNarrowForm() {
        let controller = screen("RegistrationScreen")
        mount(controller)
        let scroll = descendants(controller.view, KeyboardScrollView.self).first!
        let email = descendants(controller.view, StyledTextField.self).first { $0.placeholder == "E-mail" }!
        XCTAssertTrue(email.becomeFirstResponder())
        XCTAssertTrue(email.isFirstResponder)
        let frame = controller.view.convert(CGRect(x: 0, y: 300, width: 320, height: 1000), to: window)
        NotificationCenter.default.post(name: UIResponder.keyboardWillChangeFrameNotification, object: nil,
                                        userInfo: [UIResponder.keyboardFrameEndUserInfoKey: frame])
        XCTAssertGreaterThan(scroll.contentInset.bottom, 0)
        email.text = "test@example.com"
        XCTAssertEqual(email.text, "test@example.com")
        controller.view.endEditing(true)
        NotificationCenter.default.post(name: UIResponder.keyboardWillChangeFrameNotification, object: nil,
                                        userInfo: [UIResponder.keyboardFrameEndUserInfoKey: CGRect(x: 0, y: 3000, width: 320, height: 0)])
        XCTAssertEqual(scroll.contentInset.bottom, 0)
    }
    func testPrimaryButtonLoadingKeepsAccessibleTitle() {
        let button = PrimaryButton()
        button.setTitle("Сохранить", for: .normal)
        button.isLoading = true
        button.isEnabled = false
        XCTAssertEqual(button.title(for: .normal), "Сохранить")
        XCTAssertEqual(button.accessibilityValue, "Загрузка")
        button.isLoading = false
        button.isEnabled = true
        XCTAssertNil(button.accessibilityValue)
    }

    func testFloatingKeyboardRevealsFocusedFieldWithoutShiftingOtherForms() {
        let controller = screen("RegistrationScreen")
        mount(controller, width: 600)
        let scroll = descendants(controller.view, KeyboardScrollView.self).first!
        let email = descendants(controller.view, StyledTextField.self).first { $0.placeholder == "E-mail" }!
        XCTAssertTrue(email.becomeFirstResponder())
        settle()
        let field = email.convert(email.bounds, to: window)
        let keyboard = CGRect(x: field.minX, y: field.minY - 10, width: field.width, height: 170)
        NotificationCenter.default.post(name: UIResponder.keyboardWillChangeFrameNotification, object: nil,
                                        userInfo: [UIResponder.keyboardFrameEndUserInfoKey: keyboard])
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        XCTAssertFalse(email.convert(email.bounds, to: window).intersects(keyboard), "Floating keyboard covers the input")
        controller.view.endEditing(true)
        NotificationCenter.default.post(name: UIResponder.keyboardWillChangeFrameNotification, object: nil,
                                        userInfo: [UIResponder.keyboardFrameEndUserInfoKey: window.bounds])
        XCTAssertEqual(scroll.contentInset.bottom, 0, "An unfocused form reacted to another screen's keyboard")
    }

    func testTextInputsFollowLiveContentSizeChanges() {
        for name in ["RegistrationScreen", "TrainingDetails", "ExerciseInstructions"] {
            let controller = auditScreen(name, backend: UIAuditBackend())
            mount(controller)
            for category in [UIContentSizeCategory.accessibilityExtraExtraExtraLarge, .large] {
                host.setOverrideTraitCollection(UITraitCollection(preferredContentSizeCategory: category), forChild: controller)
                settle()
                assertReadableContent(controller, context: "\(name)-live-\(category.rawValue)")
            }
            removeScreen(controller)
        }
    }
    func testRetryTitleStaysOnOneLineThroughStatusChangesAndResize() {
        let controller = UIViewController()
        let status = RequestStatusView()
        controller.view.addSubview(status)
        status.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            status.leadingAnchor.constraint(equalTo: controller.view.leadingAnchor), status.trailingAnchor.constraint(equalTo: controller.view.trailingAnchor),
            status.topAnchor.constraint(equalTo: controller.view.topAnchor), status.bottomAnchor.constraint(equalTo: controller.view.bottomAnchor)
        ])
        status.onRetry = {}
        mount(controller, width: 320)
        let retry = descendants(status, PrimaryButton.self).first!
        let width = controller.view.constraints.first { $0.firstAttribute == .width && $0.secondItem == nil }!
        for size: CGFloat in [320, 200, 640, 320] {
            width.constant = size
            for phase: ScreenPhase in [.loading, .empty, .error, .saving, .loaded, .empty] {
                status.render(phase, message: "На этот день тренировок нет")
                settle()
                if phase == .empty || phase == .error {
                    XCTAssertGreaterThanOrEqual(retry.bounds.width, 120, "Retry collapsed at \(size) / \(phase)")
                    XCTAssertLessThanOrEqual(retry.titleLabel!.bounds.height, ceil(retry.titleLabel!.font.lineHeight) + 1, "Short title wrapped at \(size) / \(phase)")
                }
            }
        }
        attachScreen(controller, name: "empty-state-regular")
    }

    func testCenteredPrimaryButtonKeepsNaturalWidthAfterCompression() {
        let button = PrimaryButton()
        button.setTitle("Повторить", for: .normal)
        button.bounds.size = CGSize(width: 70, height: 100)
        button.layoutIfNeeded()
        let controller = UIViewController()
        let stack = UIStackView(arrangedSubviews: [button])
        stack.axis = .vertical
        stack.alignment = .center
        controller.view.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: controller.view.leadingAnchor), stack.trailingAnchor.constraint(equalTo: controller.view.trailingAnchor),
            stack.centerYAnchor.constraint(equalTo: controller.view.centerYAnchor)
        ])
        mount(controller)
        XCTAssertGreaterThanOrEqual(button.bounds.width, 120)
        XCTAssertLessThanOrEqual(button.titleLabel!.bounds.height, ceil(button.titleLabel!.font.lineHeight) + 1)
    }

    private func removeScreen(_ controller: UIViewController) {
        controller.dismiss(animated: false)
        controller.willMove(toParent: nil)
        controller.view.removeFromSuperview()
        controller.removeFromParent()
    }

    private func auditScreen(_ name: String, backend: UIAuditBackend) -> UIViewController {
        let services = backend.services
        let controller: UIViewController
        if let index = ["profile": 0, "today": 1, "calendar": 2, "subscription": 3][name] {
            let tabs = UIStoryboard(name: "Main", bundle: .main).instantiateViewController(withIdentifier: "Workspace") as! UITabBarController
            injectDependencies(into: tabs, services: services, router: nil)
            controller = tabs.viewControllers![index]
            controller.removeFromParent()
        } else if name == "startup" {
            controller = UIStoryboard(name: "Main", bundle: .main).instantiateInitialViewController()!
        } else {
            controller = UIStoryboard(name: "Main", bundle: .main).instantiateViewController(withIdentifier: name)
        }
        injectDependencies(into: controller, services: services, router: nil)
        if let details = controller as? trainingFullViewController {
            details.item = ScheduledExercise(day: TrainingDay(date: Date()), exercise: backend.exercise, assignment: backend.assignment,
                                             comment: "Выполнено", position: 0)
        }
        (controller as? trainingInstructionViewController)?.exercise = backend.exercise
        (controller as? enterCodeViewController)?.verification = PhoneVerification(id: "test-verification")
        return controller
    }

    private func assertReadableContent(_ controller: UIViewController, context: String, file: StaticString = #filePath, line: UInt = #line) {
        func visible(_ view: UIView) -> Bool {
            if view.isHidden || view.alpha < 0.01 { return false }
            return view.superview.map(visible) ?? true
        }
        func inNavigationBar(_ view: UIView) -> Bool {
            if view is UINavigationBar { return true }
            return view.superview.map(inNavigationBar) ?? false
        }
        for label in descendants(controller.view, UILabel.self) where visible(label) && !inNavigationBar(label) && !(label.text ?? "").isEmpty {
            let needed = label.sizeThatFits(CGSize(width: label.bounds.width, height: .greatestFiniteMagnitude))
            XCTAssertGreaterThan(label.bounds.width, 0, "Zero text width: \(context) / \(label.text!)", file: file, line: line)
            XCTAssertLessThanOrEqual(ceil(needed.height), ceil(label.bounds.height) + 1, "Clipped text: \(context) / \(label.text!)", file: file, line: line)
            if label.numberOfLines == 1 && !label.adjustsFontSizeToFitWidth {
                let naturalWidth = (label.text! as NSString).size(withAttributes: [.font: label.font!]).width
                XCTAssertLessThanOrEqual(naturalWidth, label.bounds.width + 1, "Truncated text: \(context) / \(label.text!)", file: file, line: line)
            }
        }
        for field in descendants(controller.view, StyledTextField.self) where visible(field) {
            let expected = AppTheme.font(compatibleWith: controller.traitCollection)
            XCTAssertEqual(field.font!.pointSize, expected.pointSize, accuracy: 0.5, "Field ignores Dynamic Type: \(context)", file: file, line: line)
            XCTAssertGreaterThanOrEqual(field.textRect(forBounds: field.bounds).height + 1, field.font!.lineHeight, "Clipped field: \(context) / \(field.placeholder ?? "")", file: file, line: line)
        }
        for text in descendants(controller.view, UITextView.self) where visible(text) {
            let expected = AppTheme.font(compatibleWith: controller.traitCollection)
            XCTAssertEqual(text.font!.pointSize, expected.pointSize, accuracy: 0.5, "Text view ignores Dynamic Type: \(context)", file: file, line: line)
        }
        for button in descendants(controller.view, PrimaryButton.self) where visible(button) {
            XCTAssertGreaterThanOrEqual(button.bounds.height, 44, "Small button: \(context)", file: file, line: line)
            if let scroll = ancestors(button).first(where: { $0 is UIScrollView }) as? UIScrollView {
                let rect = button.convert(button.bounds, to: scroll)
                XCTAssertGreaterThanOrEqual(rect.minX, -1, "Horizontal overflow: \(context)", file: file, line: line)
                XCTAssertLessThanOrEqual(rect.maxX, scroll.bounds.width + 1, "Horizontal overflow: \(context)", file: file, line: line)
            }
        }
    }

    private func ancestors(_ view: UIView) -> [UIView] {
        guard let parent = view.superview else { return [] }
        return [parent] + ancestors(parent)
    }

    func testEveryScreenAtPhoneAndTabletWidthsAndTextSizes() {
        let names = ["LoginScreen", "PhoneScreen", "CodeScreen", "RegistrationScreen", "ProfileEditor", "profile", "today", "calendar",
                     "subscription", "SelectedDayScreen", "TrainingDetails", "ExerciseInstructions", "ExerciseInstructionsCalendar"]
        for large in [false, true] {
            for width: CGFloat in [320, 600] {
                for name in names {
                    let backend = UIAuditBackend()
                    backend.longContent = true
                    let controller = auditScreen(name, backend: backend)
                    mount(controller, width: width, largeText: large)
                    let context = "\(name)-w\(Int(width))-\(large ? "AX" : "regular")"
                    assertReadableContent(controller, context: context)
                    if width == 320 { attachScreen(controller, name: context) }
                    if large {
                        for scroll in descendants(controller.view, UIScrollView.self) where !scroll.isHidden && scroll.bounds.height > 0 && scroll.contentSize.height > scroll.bounds.height {
                            scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: max(-scroll.adjustedContentInset.top, scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom)), animated: false)
                        }
                        settle()
                        for button in descendants(controller.view, PrimaryButton.self) where !button.isHidden {
                            guard let scroll = ancestors(button).first(where: { $0 is UIScrollView }) as? UIScrollView else { continue }
                            let rect = button.convert(button.bounds, to: scroll)
                            let viewport = scroll.bounds.inset(by: scroll.adjustedContentInset)
                            XCTAssertGreaterThan(rect.intersection(viewport).height, min(44, button.bounds.height) - 1, "Unreachable button: \(context)")
                        }
                        if width == 320 { attachScreen(controller, name: context + "-bottom") }
                    }
                    removeScreen(controller)
                }
            }
        }
    }

    func testDataScreensInLoadingEmptyAndErrorStates() {
        for large in [false, true] {
            for outcome in [UIAuditBackend.Outcome.loading, .empty, .error] {
                for name in ["startup", "profile", "today", "calendar", "SelectedDayScreen", "ProfileEditor", "ExerciseInstructions", "ExerciseInstructionsCalendar"] {
                    let backend = UIAuditBackend()
                    backend.profileOutcome = ["startup", "profile", "ProfileEditor"].contains(name) ? outcome : .data
                    backend.trainingOutcome = outcome
                    backend.imageOutcome = outcome
                    let controller = auditScreen(name, backend: backend)
                    mount(controller, width: 320, largeText: large)
                    let context = "\(name)-\(outcome)-\(large ? "AX" : "regular")"
                    assertReadableContent(controller, context: context)
                    for status in descendants(controller.view, RequestStatusView.self) where !status.isHidden {
                        let retry = descendants(status, PrimaryButton.self).first!
                        if !retry.isHidden && !large {
                            XCTAssertLessThanOrEqual(retry.titleLabel!.bounds.height, ceil(retry.titleLabel!.font.lineHeight) + 1, context)
                        }
                    }
                    if !large { attachScreen(controller, name: context) }
                    removeScreen(controller)
                }
            }
        }
    }

    func testAuthValidationAndBusyButtonLayout() {
        for large in [false, true] {
            for outcome in [UIAuditBackend.Outcome.loading, .error] {
                for name in ["PhoneScreen", "CodeScreen", "RegistrationScreen", "ProfileEditor"] {
                    let backend = UIAuditBackend()
                    backend.authOutcome = outcome
                    backend.saveOutcome = outcome
                    let controller = auditScreen(name, backend: backend)
                    mount(controller, largeText: large)
                    if let phone = controller as? enterTelephoneViewController {
                        phone.enterButtonAction(())
                        settle()
                        assertReadableContent(phone, context: "phone-validation")
                        phone.enterTelephoneTextField.text = "+70000000000"
                        phone.enterButtonAction(())
                        XCTAssertFalse(phone.enterButton.isEnabled)
                    } else if let code = controller as? enterCodeViewController {
                        code.enterButtonAction(())
                        settle()
                        assertReadableContent(code, context: "code-validation")
                        code.codeTextField.text = "123456"
                        code.enterButtonAction(())
                        XCTAssertFalse(code.enterButtonOutlet.isEnabled)
                    } else if let form = controller as? ProfileFormViewController {
                        form.lastNameTextField.text = ""
                        form.registerButtonAction(())
                        settle()
                        assertReadableContent(form, context: "registration-validation")
                        form.lastNameTextField.text = "Анна Примерова"
                        form.dateTextField.text = "01.01.1990"
                        form.emailTextField.text = "anna@example.com"
                        form.heathTextField.text = "Без ограничений"
                        _ = form.zhenshina.accessibilityActivate()
                        form.registerButtonAction(())
                        XCTAssertFalse(form.registerButtonOutlet.isEnabled)
                    }
                    settle()
                    assertReadableContent(controller, context: "\(name)-\(outcome)-\(large)")
                    let button = descendants(controller.view, PrimaryButton.self).first!
                    XCTAssertEqual(button.isEnabled, outcome == .error)
                    attachScreen(controller, name: "\(name)-\(outcome)-\(large ? "AX" : "regular")")
                    removeScreen(controller)
                }
            }
        }
    }

    func testTrainingSaveBusyAndFailurePreserveComment() {
        for large in [false, true] {
            for outcome in [UIAuditBackend.Outcome.loading, .error] {
                let backend = UIAuditBackend()
                backend.saveOutcome = outcome
                let controller = auditScreen("TrainingDetails", backend: backend) as! trainingFullViewController
                mount(controller, largeText: large)
                controller.comment.text = "Новый комментарий о выполнении"
                controller.saveButton(())
                XCTAssertFalse(controller.saveButtonOutlet.isEnabled)
                XCTAssertFalse(controller.backButtonOutlet.isEnabled)
                XCTAssertFalse(controller.comment.isEditable)
                settle()
                XCTAssertEqual(controller.comment.text, "Новый комментарий о выполнении")
                XCTAssertEqual(controller.saveButtonOutlet.isEnabled, outcome == .error)
                XCTAssertEqual(controller.backButtonOutlet.isEnabled, outcome == .error)
                XCTAssertEqual(controller.comment.isEditable, outcome == .error)
                XCTAssertEqual(controller.isModalInPresentation, outcome == .loading)
                if outcome == .error { XCTAssertTrue(controller.presentedViewController is UIAlertController) }
                assertReadableContent(controller, context: "TrainingDetails-save-\(outcome)-\(large)")
                removeScreen(controller)
            }
        }
    }

    private func attachScreen(_ controller: UIViewController, name: String) {
        let renderer = UIGraphicsImageRenderer(bounds: controller.view.bounds)
        let image = renderer.image { _ in controller.view.drawHierarchy(in: controller.view.bounds, afterScreenUpdates: true) }
        let attachment = XCTAttachment(image: image)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

}

/// Controlled responses keep transient loading/error screens visible for layout checks.
private final class UIAuditBackend: AuthenticationService, ProfileRepository, TrainingRepository, ExerciseImageRepository {
    enum Outcome { case data, loading, empty, error }
    private let base = TestBackend()
    var profileOutcome = Outcome.data
    var trainingOutcome = Outcome.data
    var imageOutcome = Outcome.data
    var authOutcome = Outcome.data
    var saveOutcome = Outcome.data
    var longContent = false
    var currentUser: SessionUser? { base.currentUser }
    var exercise: Exercise {
        Exercise(id: "walking", name: longContent ? "Ходьба в комфортном темпе с постепенным увеличением продолжительности" : "Ходьба",
                 details: String(repeating: "Пройдите в спокойном темпе. Сделайте перерыв при усталости. ", count: longContent ? 12 : 1))
    }
    var assignment: String { longContent ? "Пройдите десять минут в спокойном темпе, затем отдохните и повторите упражнение." : "10 минут" }
    var services: AppServices { AppServices(authentication: self, profiles: self, trainings: self, images: self, notifications: TestNotifications(), links: UIAuditLinks()) }
    private func respond<T>(_ value: Result<T, Error>, to completion: @escaping (Result<T, Error>) -> Void) { DispatchQueue.main.async { completion(value) } }
    private func intercept<T>(_ outcome: Outcome, empty: T, completion: @escaping (Result<T, Error>) -> Void) -> Bool {
        switch outcome {
        case .loading: return true
        case .empty: respond(.success(empty), to: completion); return true
        case .error: respond(.failure(AppError.timedOut), to: completion); return true
        case .data: return false
        }
    }
    func requestCode(phoneNumber: String, completion: @escaping (Result<PhoneVerification, Error>) -> Void) {
        if !intercept(authOutcome, empty: PhoneVerification(id: ""), completion: completion) { base.requestCode(phoneNumber: phoneNumber, completion: completion) }
    }
    func signIn(verification: PhoneVerification, code: String, completion: @escaping (Result<SessionUser, Error>) -> Void) {
        if !intercept(authOutcome, empty: currentUser!, completion: completion) { base.signIn(verification: verification, code: code, completion: completion) }
    }
    func signOut() throws { try base.signOut() }
    func fetchProfile(userID: String, completion: @escaping (Result<UserProfile?, Error>) -> Void) {
        if intercept(profileOutcome, empty: nil, completion: completion) { return }
        base.fetchProfile(userID: userID) { [self] result in
            completion(result.map { profile in
                guard var profile = profile else { return nil }
                if longContent { profile.name = "Анна Александровна Примерова с длинной фамилией"; profile.email = "very.long.address.for.layout@example.com" }
                return profile
            })
        }
    }
    func createProfile(userID: String, draft: ProfileDraft, completion: @escaping (Result<Void, Error>) -> Void) {
        if !intercept(saveOutcome, empty: (), completion: completion) { base.createProfile(userID: userID, draft: draft, completion: completion) }
    }
    func updateProfile(userID: String, draft: ProfileDraft, completion: @escaping (Result<Void, Error>) -> Void) { createProfile(userID: userID, draft: draft, completion: completion) }
    func fetchTrainer(id: String, completion: @escaping (Result<Trainer?, Error>) -> Void) { base.fetchTrainer(id: id, completion: completion) }
    func registerDevice(userID: String, token: String, completion: @escaping (Result<Void, Error>) -> Void) { respond(.success(()), to: completion) }
    func fetchSchedule(userID: String, day: TrainingDay, completion: @escaping (Result<[ScheduledExercise], Error>) -> Void) {
        if intercept(trainingOutcome, empty: [], completion: completion) { return }
        respond(.success([ScheduledExercise(day: day, exercise: exercise, assignment: assignment, comment: nil, position: 0)]), to: completion)
    }
    func fetchTrainingDays(userID: String, completion: @escaping (Result<[TrainingDay], Error>) -> Void) {
        if !intercept(trainingOutcome, empty: [], completion: completion) { base.fetchTrainingDays(userID: userID, completion: completion) }
    }

    func saveComment(userID: String, item: ScheduledExercise, comment: String, completion: @escaping (Result<Void, Error>) -> Void) {
        if !intercept(saveOutcome, empty: (), completion: completion) { base.saveComment(userID: userID, item: item, comment: comment, completion: completion) }
    }
    func fetchImage(exerciseID: String, completion: @escaping (Result<Data, Error>) -> Void) -> RequestCancelling {
        if intercept(imageOutcome, empty: Data(), completion: completion) { return AnyRequestCancellation {} }
        return base.fetchImage(exerciseID: exerciseID, completion: completion)
    }
}
private struct UIAuditLinks: ExternalLinkOpening { func open(_ destination: ExternalDestination) {} }
