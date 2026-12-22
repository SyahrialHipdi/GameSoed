extends Node

@onready var label_score: Label = $LabelScore

var score = 0

func add_coin():
	score += 1
	label_score.text = "SCORE: " + str(score)
	
