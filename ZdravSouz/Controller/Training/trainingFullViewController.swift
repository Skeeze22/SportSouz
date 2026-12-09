//
//  trainingFullViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 07.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Показывает задание и тренера, сохраняет комментарий с подтверждением записи и защитой исходной сессии
class trainingFullViewController: AppViewController {
    /// Архивный индикатор названия; скрыт, потому что упражнение уже передано в item
    @IBOutlet weak var trenActivityIndicator: UIActivityIndicatorView!
    /// Индикатор отдельного запроса назначенного тренера
    @IBOutlet weak var trenerActivityIndicator: UIActivityIndicatorView!
    /// Архивный индикатор задания; скрыт, потому что задание уже передано в item
    @IBOutlet weak var zadanActivityIndicator: UIActivityIndicatorView!
    /// Название выбранного упражнения
    @IBOutlet weak var name: UILabel!
    /// Задание на исходный календарный день
    @IBOutlet weak var info: UILabel!
    /// Имя тренера или состояние его загрузки/отсутствия
    @IBOutlet weak var trainer: UILabel!
    /// Редактируемый комментарий, растущий вместе с содержимым
    @IBOutlet weak var comment: UITextView!
    /// Действие подтверждённого сохранения комментария
    @IBOutlet weak var saveButtonOutlet: UIButton!
    /// Возврат, блокируемый на время записи
    @IBOutlet weak var backButtonOutlet: UIBarButtonItem!
    /// Назначение, которое вызывающий экран обязан передать до загрузки представления
    var item: ScheduledExercise?
    /// Обновляет вызывающий список после успешного сохранения и закрытия экрана
    var onSave: (() -> Void)?
    /// Сессия, к которой относится редактируемый комментарий
    private var sessionContext: SessionContext?
    /// Независимое состояние чтения назначенного тренера
    private let trainerState = RequestState<Trainer?>()
    /// Состояние записи, блокирующее повторную отправку и преждевременное закрытие
    private let saveState = RequestState<Void>()

    /// Сохраняет контекст, отображает переданное назначение и комментарий, затем начинает чтение тренера
    override func viewDidLoad() {
        super.viewDidLoad()
        sessionContext = SessionContext(user: services.authentication.currentUser)
        [trenActivityIndicator, zadanActivityIndicator].forEach { $0?.stopAnimating(); $0?.isHidden = true }
        comment.accessibilityLabel = L10n.text("Комментарий о выполнении")
        comment.isScrollEnabled = false
        comment.heightAnchor.constraint(greaterThanOrEqualToConstant: 160).isActive = true
        let state = AppTheme.label(item?.isCompleted == true ? L10n.text("Выполнено · комментарий можно изменить") : L10n.text("Ещё не выполнено"), style: .headline)
        ScreenLayout.install(in: view, views: [CardView.containing([name, info, trainer, trenActivityIndicator, trenerActivityIndicator, zadanActivityIndicator]), state,
            AppTheme.label("Комментарий о выполнении", style: .headline), CardView.containing([comment]), saveButtonOutlet])
        trainerState.onChange = { [weak self] in self?.renderTrainer() }
        saveState.onChange = { [weak self] in self?.renderSave() }
        guard let item = item else { saveButtonOutlet.isEnabled = false; showError(AppError.missingContext); return }
        name.text = item.exercise.name.isEmpty ? L10n.text("Название не указано") : item.exercise.name
        info.text = item.assignment.isEmpty ? L10n.text("Задание не указано") : item.assignment
        comment.text = item.comment ?? ""
        loadTrainer()
        renderSave()
    }
    /// Читает профиль и назначенного тренера; отсутствие назначения даёт empty
    private func loadTrainer() {
        authenticatedRequest(trainerState, isEmpty: { $0 == nil }) { user, completion in
            services.profiles.fetchProfile(userID: user.id) { [weak self] result in
                guard let self = self, self.trainerState.isBusy else { return }
                switch result {
                case .failure(let error): completion(.failure(error))
                case .success(let profile):
                    guard let profile = profile else { completion(.failure(AppError.invalidRecord(L10n.text("профиль отсутствует")))); return }
                    guard let id = profile.trainerID else { completion(.success(nil)); return }
                    self.services.profiles.fetchTrainer(id: id, completion: completion)
                }
            }
        }
    }
    /// Показывает имя тренера, отсутствие назначения или ошибку с повтором, не изменяя комментарий
    private func renderTrainer() {
        if trainerState.isBusy { trenerActivityIndicator.startAnimating() } else { trenerActivityIndicator.stopAnimating() }
        trenerActivityIndicator.isHidden = !trainerState.isBusy
        switch trainerState.phase {
        case .loaded:
            if let value = trainerState.value ?? nil {
                let initial = value.firstName.trimmingCharacters(in: .whitespacesAndNewlines).first.map { "\($0)." } ?? ""
                let last = value.lastName.trimmingCharacters(in: .whitespacesAndNewlines)
                let title = last.isEmpty ? value.firstName.trimmingCharacters(in: .whitespacesAndNewlines) : "\(last) \(initial)"
                trainer.text = title.isEmpty ? L10n.text("Имя тренера не указано") : L10n.format("Тренер: %@", title)
            }
        case .empty: trainer.text = L10n.text("Тренер не назначен или не найден")
        case .error:
            trainer.text = L10n.text("Не удалось загрузить тренера")
            if let error = trainerState.error { showError(error, retry: { [weak self] in self?.loadTrainer() }) }
        case .loading: trainer.text = L10n.text("Загрузка тренера…")
        default: break
        }
    }
    /// Инвалидирует чтение тренера, завершает ввод и закрывает экран вне активного сохранения
    /// - Parameter sender: Инициатор действия UIKit
    @IBAction func backButton(_ sender: Any) {
        guard !saveState.isBusy else { return }
        trainerState.reset()
        view.endEditing(true)
        dismiss(animated: true)
    }
    /// Проверяет исходную сессию и непустой комментарий, затем начинает запись для исходного назначения
    /// При ошибке текст остаётся доступен для повтора
    /// - Parameter sender: Инициатор действия UIKit
    @IBAction func saveButton(_ sender: Any) {
        guard !saveState.isBusy else { return }
        guard sessionContext?.matches(services.authentication.currentUser) == true else { saveState.fail(AppError.signedOut); return }
        guard let item = item else { saveState.fail(AppError.missingContext); return }
        let value = (comment.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { saveState.fail(InputValidationError.comment); return }
        view.endEditing(true)
        authenticatedRequest(saveState, phase: .saving) { user, completion in
            services.trainings.saveComment(userID: user.id, item: item, comment: value, completion: completion)
        }
    }
    /// Согласует доступность комментария и возврата со статусом записи; закрывает экран только после success
    private func renderSave() {
        saveButtonOutlet.isEnabled = !saveState.isBusy && item != nil
        saveButtonOutlet.showLoading(saveState.isBusy)
        backButtonOutlet.isEnabled = !saveState.isBusy
        comment.isEditable = !saveState.isBusy
        if #available(iOS 13.0, *) { isModalInPresentation = saveState.isBusy }
        if saveState.phase == .loaded { dismiss(animated: true, completion: onSave) }
        if saveState.phase == .error, let error = saveState.error { showError(error, retry: { [weak self] in self?.saveButton(()) }) }
    }
}
