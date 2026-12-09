//
//  trainingInstructionViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 08.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Показывает переданную инструкцию и независимо загружает иллюстрацию с отменой
class trainingInstructionViewController: AppViewController {
    /// Архивный индикатор описания; скрыт, поскольку текст уже передан в exercise
    @IBOutlet weak var commentActivityIndicator: UIActivityIndicatorView!
    /// Индикатор загрузки иллюстрации
    @IBOutlet weak var imageActivityIndicator: UIActivityIndicatorView!
    /// Архивный индикатор названия; скрыт, поскольку название уже передано в exercise
    @IBOutlet weak var nameActivityIndicator: UIActivityIndicatorView!
    /// Название упражнения или пояснение отсутствующего контекста
    @IBOutlet weak var name: UILabel!
    /// Иллюстрация либо системная заглушка при ожидании/ошибке
    @IBOutlet weak var imageupr: UIImageView!
    /// Полный текст инструкции без собственного внутреннего скролла
    @IBOutlet weak var opis: UITextView!
    /// Упражнение, передаваемое вызывающим экраном до загрузки представления
    var exercise: Exercise?
    /// Поколение и результат запроса иллюстрации
    private let imageState = RequestState<Data>()
    /// Дескриптор отмены текущей загрузки
    private var imageRequest: RequestCancelling?
    /// Состояние внутри области иллюстрации с отдельным действием повтора
    private var imageStatus: RequestStatusView!

    /// Строит адаптивную инструкцию, показывает переданные тексты и запускает иллюстрацию при наличии контекста
    override func viewDidLoad() {
        super.viewDidLoad()
        nameActivityIndicator.stopAnimating()
        commentActivityIndicator.stopAnimating()
        nameActivityIndicator.isHidden = true
        commentActivityIndicator.isHidden = true
        opis.isScrollEnabled = false
        opis.isEditable = false
        opis.accessibilityTraits = .staticText
        opis.accessibilityLabel = L10n.text("Описание упражнения")
        imageupr.removeConstraints(imageupr.constraints)
        imageupr.contentMode = .scaleAspectFit
        imageupr.heightAnchor.constraint(equalToConstant: 240).isActive = true
        imageupr.accessibilityLabel = L10n.text("Иллюстрация упражнения")
        imageupr.isAccessibilityElement = true
        ScreenLayout.install(in: view, views: [name, imageupr, AppTheme.label("Описание упражнения", style: .headline), opis,
            nameActivityIndicator, commentActivityIndicator, imageActivityIndicator])
        imageStatus = installStatusView(over: imageupr)
        imageStatus.onRetry = { [weak self] in self?.loadImage() }
        imageState.onChange = { [weak self] in self?.renderImage() }
        guard let exercise = exercise else {
            name.text = L10n.text("Упражнение не выбрано")
            imageState.fail(AppError.missingContext)
            return
        }
        name.text = exercise.name.isEmpty ? L10n.text("Название не указано") : exercise.name
        opis.text = exercise.details.isEmpty ? L10n.text("Описание отсутствует") : exercise.details
        loadImage()
    }
    /// Инвалидирует старый результат, явно отменяет прежний запрос и начинает проверяемую загрузку
    /// Полученные байты должны декодироваться в UIImage до принятия успеха
    private func loadImage() {
        guard let exercise = exercise else { imageState.fail(AppError.missingContext); return }
        imageState.reset()
        imageRequest?.cancel()
        let token = imageState.begin()
        imageRequest = services.images.fetchImage(exerciseID: exercise.id) { [weak self] result in
            guard let self = self else { return }
            let checked = result.flatMap { data -> Result<Data, Error> in
                UIImage(data: data) == nil ? .failure(AppError.invalidRecord(L10n.text("изображение"))) : .success(data)
            }
            self.imageState.finish(token, checked)
        }
    }
    /// Показывает принятую иллюстрацию или состояние повтора; при таймауте явно отменяет транспорт
    private func renderImage() {
        if imageState.isBusy { imageActivityIndicator.startAnimating() } else { imageActivityIndicator.stopAnimating() }
        imageActivityIndicator.isHidden = !imageState.isBusy
        imageStatus.render(imageState.phase, message: imageState.error?.localizedDescription ?? L10n.text("Загрузка изображения…"))
        if let data = imageState.value, imageState.phase == .loaded { imageupr.image = UIImage(data: data) }
        else {
            if #available(iOS 13.0, *) { imageupr.image = UIImage(systemName: "photo") }
            else { imageupr.image = nil }
        }
        if let error = imageState.error, case AppError.timedOut = error { imageRequest?.cancel() }
    }
    /// Отменяет загрузку при реальном закрытии или удалении экрана из контейнера
    /// - Parameter animated: Признак анимированного исчезновения от UIKit
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isBeingDismissed || isMovingFromParent { cancelImage() }
    }
    /// Инвалидирует поколение перед отменой транспорта и освобождает дескриптор
    private func cancelImage() { imageState.reset(); imageRequest?.cancel(); imageRequest = nil }
    /// Отменяет иллюстрацию и закрывает инструкци
    /// - Parameter sender: Инициатор действия UIKit; значение не используется
    @IBAction func backButton(_ sender: Any) { cancelImage(); dismiss(animated: true) }
    /// Запрашивает отмену оставшегося транспорта при освобождении экрана
    deinit { imageRequest?.cancel() }
}
