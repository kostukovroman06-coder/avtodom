extends Node
# Обёртка над RuStore SDK: отзывы и обновления. Без плагинов игра тоже работает.

var review = null
var updater = null

func _ready() -> void:
	if OS.get_name() != "Android":
		return
	review = _manager("RuStoreGodotReviewManager")
	updater = _manager("RuStoreGodotAppUpdateManager")
	if review:
		review.on_request_review_flow_success.connect(_launch_review)
		review.on_request_review_flow_failure.connect(_fail)
		review.on_launch_review_flow_failure.connect(_fail)
	if updater:
		updater.on_get_app_update_info_success.connect(_on_update_info)
		updater.on_get_app_update_info_failure.connect(_fail)
		updater.on_start_update_flow_failure.connect(_fail)
		updater.get_app_update_info()

func _manager(class_id: String):
	for info in ProjectSettings.get_global_class_list():
		if str(info["class"]) == class_id:
			var script = load(info["path"])
			if script:
				return script.get_instance()
	print("RuStore: не найден класс ", class_id)
	return null

func available() -> bool:
	return review != null

func request_review() -> void:
	if review:
		review.request_review_flow()
	else:
		State.say("Оценка доступна в версии из RuStore")

func _launch_review() -> void:
	review.launch_review_flow()

func _on_update_info(info) -> void:
	# 2 = есть обновление.
	if info.updateAvailability == 2:
		updater.start_update_flow_delayed()

func _fail(error) -> void:
	print("RuStore: ", error.description)
