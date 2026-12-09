@tool
extends EditorPlugin
## Android dışa aktarımına LossoServices AAR'ını, Google kütüphanelerini ve
## AdMob uygulama kimliğini (manifest meta-data) ekler. Ayarlar: res://config/services.cfg

var _exp: LossoExport


func _enter_tree() -> void:
	_exp = LossoExport.new()
	add_export_plugin(_exp)


func _exit_tree() -> void:
	remove_export_plugin(_exp)
	_exp = null


class LossoExport extends EditorExportPlugin:
	const AAR := "losso_services/bin/LossoServices-release.aar"
	## android_plugin/build.gradle ile aynı sürümler olmalı.
	const DEPS := [
		"com.android.billingclient:billing:8.3.0",
		"com.google.android.gms:play-services-ads:25.5.0",
		"com.google.android.ump:user-messaging-platform:4.0.0",
	]
	const TEST_APP_ID := "ca-app-pub-3940256099942544~3347511713"

	func _get_name() -> String:
		return "LossoServices"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([AAR])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(DEPS)

	func _get_android_manifest_application_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
		var cfg := ConfigFile.new()
		var app_id := TEST_APP_ID
		if cfg.load("res://config/services.cfg") == OK:
			var test: bool = cfg.get_value("admob", "use_test_ids", true)
			var prod: String = str(cfg.get_value("admob", "app_id", "")).strip_edges()
			if not test and prod != "":
				app_id = prod
		return "<meta-data android:name=\"com.google.android.gms.ads.APPLICATION_ID\" android:value=\"%s\"/>\n" % app_id
