class_name LumAbilityRules
extends RefCounted

const VERSION := 1
const PRINCIPLES := {
 "space":"Пространство", "kinetic":"Кинетика", "gravity":"Гравитация",
 "magnetism":"Магнетизм", "optics":"Оптика", "acoustics":"Акустика",
 "sensing":"Сенсорика", "mechanics":"Механика", "material":"Материальные свойства",
 "protection":"Защита", "links":"Энергетические связи", "restoration":"Восстановление",
 "time":"Временные процессы", "construction":"Конструирование", "biomechanics":"Биомеханика", "sync":"Синхронизация"
}
const OPERATIONS := {
 "cut":{"name":"Пространственная граница", "principle":"space", "targets":["enemy","movable"], "forms":["beam"], "base":14},
 "step":{"name":"Короткий пространственный шаг", "principle":"space", "targets":["self"], "forms":["point"], "base":18},
 "snare":{"name":"Пространственное удержание", "principle":"space", "targets":["enemy","movable"], "forms":["point","sphere"], "base":12},
 "impulse":{"name":"Передать импульс", "principle":"kinetic", "targets":["movable","enemy"], "forms":["point","beam","sphere"], "base":10},
 "dash":{"name":"Кинетический рывок", "principle":"kinetic", "targets":["self"], "forms":["point"], "base":12},
 "reflect":{"name":"Отразить снаряд", "principle":"kinetic", "targets":["projectile"], "forms":["beam","sphere"], "base":12},
 "toggle":{"name":"Переключить механизм", "principle":"mechanics", "targets":["device"], "forms":["point","beam"], "base":8},
 "repair":{"name":"Починить механизм", "principle":"mechanics", "targets":["device"], "forms":["point"], "base":10},
 "jam":{"name":"Временно остановить устройство", "principle":"mechanics", "targets":["device"], "forms":["point","sphere"], "base":10},
 "barrier":{"name":"Создать барьер", "principle":"protection", "targets":["world"], "forms":["beam"], "base":14},
 "guard":{"name":"Защитить героя", "principle":"protection", "targets":["self"], "forms":["point"], "base":12},
 "dampen":{"name":"Погасить импульс", "principle":"protection", "targets":["movable","projectile"], "forms":["sphere","beam"], "base":8}
}
const LABELS := {"self":"Герой","enemy":"Противник","movable":"Подвижный предмет","device":"Механизм","projectile":"Снаряд","world":"Место перед героем","point":"Точка","beam":"Луч / граница","sphere":"Круговая область","press":"Нажатие F","release":"Отпускание F","none":"Без модификатора","delay":"Задержка 0.8 с","trap":"Ловушка по контакту","arm":"Предплечье","chest":"Грудь","back":"Спина","legs":"Ноги","head":"Шея / голова","shoulder":"Плечо","slash":"Штрих","ring":"Кольцо","rune":"Руна"}
const TEST_HINTS := {
 "cut":"F: линия ранит врагов и режет разрушаемые стены. Смотрите HP и отверстия.",
 "step":"F: короткий скачок вперёд до препятствия. Сквозь целую стену не проходит.",
 "snare":"F рядом с ЖИВОЙ ЦЕЛЬЮ: фиолетовая область останавливает движение.",
 "impulse":"F перед ГРУЗОМ: толкните его во врага или разрушаемую стену.",
 "dash":"F: ускорение по земле. Направляйте героя в свободный проход.",
 "reflect":"Включите СНАРЯДЫ. F: возвращённый снаряд повреждает врага.",
 "toggle":"F перед УЗЛОМ: меняется питание и открывается связанный проход.",
 "repair":"F перед неисправным УЗЛОМ: восстановите питание. Повторный ремонт не тратит заряд.",
 "jam":"F перед УЗЛОМ или ДРОНОМ: временно отключите устройство или луч.",
 "barrier":"Включите СНАРЯДЫ. F: стена принимает попадания и имеет прочность.",
 "guard":"Включите СНАРЯДЫ. F: личный щит поглощает следующие попадания.",
 "dampen":"Включите СНАРЯДЫ. F: область тормозит приближающиеся снаряды."
}
const ZONES := ["arm","shoulder","chest","back","legs","head"]
const DRAWINGS := ["slash","ring","rune"]

static func default_config() -> Dictionary:
 return {"rules_version":VERSION,"principle":"space","action":"cut","target":"enemy","form":"beam","activation":"press","modifier":"none","power":1,"duration":2,"range":2,"zone":"arm","drawing":"slash","title":"Мой рисунок"}

static func compile(config: Dictionary, unlocked: Array) -> Dictionary:
 var c := config.duplicate(true)
 var errors: Array[String] = []
 if int(c.get("rules_version",0)) != VERSION: errors.append("Версия правил не поддерживается; пересоберите чертёж")
 var principle := str(c.get("principle",""))
 var action := str(c.get("action",""))
 if not PRINCIPLES.has(principle): errors.append("Неизвестный принцип")
 if principle not in unlocked: errors.append("Принцип ещё не исследован")
 if not OPERATIONS.has(action):
  errors.append("Операция ещё не реализована")
  return {"ok":false,"errors":errors,"cost":0,"load":0}
 var op: Dictionary = OPERATIONS[action]
 if op.principle != principle: errors.append("Действие принадлежит другому принципу")
 if c.get("target","") not in op.targets: errors.append("Действие не поддерживает эту цель")
 if c.get("form","") not in op.forms: errors.append("Действие не поддерживает эту форму")
 if c.get("activation","") not in ["press","release"]: errors.append("Способ активации не реализован")
 if c.get("modifier","") not in ["none","delay","trap"]: errors.append("Модификатор не реализован")
 if c.get("modifier") == "trap" and action not in ["cut","snare","impulse","jam","dampen"]: errors.append("Это действие нельзя поставить как контактную ловушку")
 if c.get("zone","") not in ZONES: errors.append("Неизвестная зона тела")
 if c.get("drawing","") not in DRAWINGS: errors.append("Неизвестный рисунок")
 for key in ["power","duration","range"]:
  var value: Variant = c.get(key)
  if not (value is int or value is float) or not is_finite(float(value)) or float(value) != floorf(float(value)) or int(value)<1 or int(value)>3:
   errors.append("Параметр %s должен быть целым числом от 1 до 3" % key)
 if not errors.is_empty(): return {"ok":false,"errors":errors,"cost":0,"load":0}
 var p := int(c.power)
 var d := int(c.duration)
 var r := int(c.range)
 var area_cost := 5 if c.form == "sphere" else 0
 var mod_cost := 4 if c.modifier != "none" else 0
 var cost := int(op.base) + (p-1)*5 + (d-1)*2 + (r-1)*4 + area_cost + mod_cost
 var load_value := p+d+r+area_cost/5+mod_cost/4
 var preferred: bool = (c.zone=="arm" and c.form=="point") or (c.zone=="chest" and principle=="protection") or (c.zone=="legs" and c.target=="self") or (c.zone=="back" and c.modifier=="trap")
 if preferred: load_value=maxi(3,load_value-1)
 if load_value>10: errors.append("Сложность рисунка превышает 10; уменьшите параметры")
 return {"ok":errors.is_empty(),"errors":errors,"config":c,"cost":cost,"load":load_value,"damage":p+1,"seconds":float(d)+1,"reach":100.0+60.0*r,"radius":36.0+14.0*r,"impulse":220.0+110.0*p,"description":"%s → %s · %s · %s" % [PRINCIPLES[principle],op.name,LABELS.get(c.target,c.target),LABELS.get(c.modifier,c.modifier)]}
