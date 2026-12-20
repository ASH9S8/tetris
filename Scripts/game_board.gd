
extends Node2D

const COLUMNS = 10
const ROWS = 20
const CELL_SIZE = 32

const FALL_INTERVAL = 1.0
const SPEED_MULTIPLIER = 0.85
var current_fall_interval = FALL_INTERVAL

const KEY_INITIAL_DELAY = 0.18
const KEY_REPEAT_INTERVAL = 0.06

var key_repeat_timer = 0.0
var held_direction = 0

var board: Array = []

var score = 0
const POINTS_PER_LINE = 100
const SAME_COLOR_BONUS = 200

@onready var score_label = $"../UI/ScoreLabel"

var match_count = 0

@onready var match_label = $"../UI/MatchLabel"
@onready var final_score_label = $"../UI/GameOverPanel/VBoxContainer/FinalScoreLabel"

var active_shape: Array = []
var active_color: Color
var active_position = Vector2i(3, 0)
var next_shape: Array = []
var next_color: Color

var fall_timer = 0.0
@onready var game_over_panel = $"../UI/GameOverPanel"
@onready var restart_button = $"../UI/GameOverPanel/VBoxContainer/RestartButton"
@onready var quit_button = $"../UI/GameOverPanel/VBoxContainer/QuitButton"
var game_over = false

var high_score = 0
const HIGH_SCORE_PATH = "user://highscore.cfg"
@onready var high_score_label = $"../UI/HighScoreLabel"

var is_paused = false

@onready var pause_panel = $"../UI/PausePanel"
@onready var pause_button = $"../UI/PauseButton"
@onready var resume_button = $"../UI/PausePanel/VBoxContainer/ResumeButton"
@onready var pause_quit_button = $"../UI/PausePanel/VBoxContainer/QuitButton"

var rng = RandomNumberGenerator.new()

func _ready():
	
	score = 0
	match_count = 0
	
	score_label.text = "Score: 0"
	match_label.text = "Matches: 0"
	
	load_high_score()

	restart_button.pressed.connect(_on_restart_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	
	rng.randomize()

	board.resize(ROWS)

	for y in range(ROWS):
		board[y] = []
		board[y].resize(COLUMNS)
		board[y].fill(null)
		
	pause_panel.hide()

	pause_button.pressed.connect(toggle_pause)
	resume_button.pressed.connect(resume_game)
	pause_quit_button.pressed.connect(_on_quit_pressed)

	generate_next_piece()
	spawn_piece()
	queue_redraw()


func _process(delta):
	if game_over:
		return
	
	if game_over or is_paused:
		return
		
	fall_timer += delta

	if fall_timer >= current_fall_interval:
		fall_timer = 0.0
		move_piece(Vector2i(0, 1))
		
	if held_direction != 0:
		key_repeat_timer -= delta

		if key_repeat_timer <= 0:
			move_piece(Vector2i(held_direction, 0))
			key_repeat_timer = KEY_REPEAT_INTERVAL
			
	if Input.is_action_pressed("ui_down"):
		move_piece(Vector2i(0, 1))


func _unhandled_input(event):
	if game_over:
		return
		
	if event.is_action_pressed("ui_cancel"):
		toggle_pause()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_P:
			toggle_pause()
			return

	if event.is_action_pressed("ui_left"):
		held_direction = -1
		key_repeat_timer = KEY_INITIAL_DELAY
		move_piece(Vector2i(-1, 0))

	elif event.is_action_pressed("ui_right"):
		held_direction = 1
		key_repeat_timer = KEY_INITIAL_DELAY
		move_piece(Vector2i(1, 0))

	elif event.is_action_released("ui_left") and held_direction == -1:
		held_direction = 0

	elif event.is_action_released("ui_right") and held_direction == 1:
		held_direction = 0



func spawn_piece():
	active_shape = next_shape
	active_color = next_color

	active_position = Vector2i(3, 0)

	generate_next_piece()

	if not can_move(active_position):
		game_over = true
		save_high_score()
		final_score_label.text = "Final Score: " + str(score)
		game_over_panel.visible = true
		print("GAME OVER!")

	queue_redraw()



func move_piece(direction: Vector2i):
	var new_position = active_position + direction

	if can_move(new_position):
		active_position = new_position
	elif direction == Vector2i(0, 1):
		lock_piece()

	queue_redraw()


func can_move(new_position: Vector2i) -> bool:
	for block in active_shape:
		var cell = new_position + block

		if cell.x < 0 or cell.x >= COLUMNS:
			return false

		if cell.y >= ROWS:
			return false

		if cell.y >= 0 and board[cell.y][cell.x] != null:
			return false

	return true


func lock_piece():
	for block in active_shape:
		var cell = active_position + block

		if cell.y >= 0:
			board[cell.y][cell.x] = active_color

	clear_lines()
	spawn_piece()
	


func clear_lines():
	var lines_cleared = 0
	var same_color_lines = 0

	var y = ROWS - 1

	while y >= 0:
		var row_is_full = true

		for x in range(COLUMNS):
			if board[y][x] == null:
				row_is_full = false
				break

		if row_is_full:
			var first_color = board[y][0]
			var same_color = true

			for x in range(1, COLUMNS):
				if board[y][x] != first_color:
					same_color = false
					break

			if same_color:
				same_color_lines += 1

			board.remove_at(y)

			var empty_row = []
			empty_row.resize(COLUMNS)
			empty_row.fill(null)

			board.insert(0, empty_row)

			lines_cleared += 1
		
		else:
			y -= 1

	if lines_cleared > 0:
		score += lines_cleared * POINTS_PER_LINE
		score += same_color_lines * SAME_COLOR_BONUS
		
		if lines_cleared >= 2:
			match_count += 1
			match_label.text = "Matches: " + str(match_count)

			if match_count % 2 == 0:
				current_fall_interval *= SPEED_MULTIPLIER
				print("Speed increased! New interval: ", current_fall_interval)

		score_label.text = "Score: " + str(score)
	
		print("Lines cleared: ", lines_cleared)
		print("Same-colour lines: ", same_color_lines)
		print("Score: ", score)
		
		

	queue_redraw()




func _draw():
	
	# Draw board background.
	var board_rect = Rect2(
		0,
		0,
		COLUMNS * CELL_SIZE,
		ROWS * CELL_SIZE
	)
	
	# Draw outer board border.
	draw_rect(
		board_rect,
		Color("#77778A"),
		false,
		3.0
	)

	draw_rect(board_rect, Color("#17171F"))
	# Draw settled blocks and empty grid.
	for y in range(ROWS):
		for x in range(COLUMNS):
			var rect = Rect2(
				x * CELL_SIZE,
				y * CELL_SIZE,
				CELL_SIZE,
				CELL_SIZE
			)

			if board[y][x] != null:
				draw_block(rect, board[y][x])

			else:
				draw_rect(rect, Color("#24242D"))

			draw_rect(rect, Color("#454550"), false)

	# Draw active piece.
	for block in active_shape:
		var cell = active_position + block

		var rect = Rect2(
			cell.x * CELL_SIZE,
			cell.y * CELL_SIZE,
			CELL_SIZE,
			CELL_SIZE
		)

		draw_rect(rect, active_color)
		draw_rect(rect, Color.WHITE, false)
		
	# Draw next piece preview panel.
	var preview_panel = Rect2(
		COLUMNS * CELL_SIZE + 20,
		100,
		180,
		150
	)
	
	draw_string(
	ThemeDB.fallback_font,
	Vector2(preview_panel.position.x + 10, preview_panel.position.y + 28),
	"NEXT PIECE",
	HORIZONTAL_ALIGNMENT_LEFT,
	-1,
	16,
	Color.WHITE
	)

	draw_rect(preview_panel, Color("#24242D"))
	draw_rect(preview_panel, Color("#77778A"), false, 2.0)

	# Draw next piece preview.
	var preview_cell_size = 24
	var preview_offset = Vector2(
		preview_panel.position.x + 30,
		preview_panel.position.y + 50
	)

	for block in next_shape:
		var rect = Rect2(
			preview_offset.x + block.x * preview_cell_size,
			preview_offset.y + block.y * preview_cell_size,
			preview_cell_size,
			preview_cell_size
		)

		draw_block(rect, next_color)
		
func _on_restart_pressed():
	get_tree().reload_current_scene()


func _on_quit_pressed():
	get_tree().quit()
	
func load_high_score():
	var config = ConfigFile.new()
	var error = config.load(HIGH_SCORE_PATH)

	if error == OK:
		high_score = config.get_value("scores", "high_score", 0)
	else:
		high_score = 0

	high_score_label.text = "High Score: " + str(high_score)
	
func save_high_score():
	if score > high_score:
		high_score = score

		var config = ConfigFile.new()
		config.set_value("scores", "high_score", high_score)
		config.save(HIGH_SCORE_PATH)

	high_score_label.text = "High Score: " + str(high_score)
	
func generate_next_piece():
	var shape_index = rng.randi_range(0, Tetromino.SHAPES.size() - 1)
	var color_index = rng.randi_range(0, Tetromino.COLORS.size() - 1)

	next_shape = Tetromino.SHAPES[shape_index]
	next_color = Tetromino.COLORS[color_index]
	
	queue_redraw()
	
func draw_block(rect: Rect2, color: Color):
	# Main block
	draw_rect(rect, color)

	# Top highlight
	var highlight_color = color.lightened(0.3)
	draw_line(
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		highlight_color,
		2.0
	)

	# Left highlight
	draw_line(
		rect.position,
		Vector2(rect.position.x, rect.end.y),
		highlight_color,
		2.0
	)

	# Bottom shadow
	var shadow_color = color.darkened(0.3)
	draw_line(
		Vector2(rect.position.x, rect.end.y),
		rect.end,
		shadow_color,
		2.0
	)

	# Right shadow
	draw_line(
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		shadow_color,
		2.0
	)
	
func toggle_pause():
	if game_over:
		return

	is_paused = not is_paused
	pause_panel.visible = is_paused


func resume_game():
	is_paused = false
	pause_panel.hide()


func _on_pause_button_pressed():
	toggle_pause()
