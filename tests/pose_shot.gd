extends SceneTree
## Geliştirme: bir Humanoid'i verilen animasyonlarla çizip kare kare görüntü al (bkz. pose_rig.gd).
## Argümanlar (-- sonrası): çıktı_klasörü model silah kalkan anim1,anim2 açı1,açı2 [zamanlar]

func _initialize() -> void:
	root.add_child.call_deferred(load("res://tests/pose_rig.gd").new())
