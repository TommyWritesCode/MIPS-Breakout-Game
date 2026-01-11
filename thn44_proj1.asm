# Thomas Nicol
# thn44

.include "display_2254_0205.asm"
.include "proj1_constants.asm"
.include "proj1_graphics.asm"
.include "proj1_levels.asm"
.include "proj1_nesfont.asm"
.include "proj1_sincos.asm"

.data
	debug_framemode: .word 0
	game_over:       .word 0

	paddle_x:        .word 0
	.eqv PADDLE_Y 10000

	ball_y:          .word 0
	ball_x:          .word 0
	ball_old_y:      .word 0
	ball_old_x:      .word 0
	ball_vx:         .word 0
	ball_vy:         .word 0

	ball_state:      .word STATE_ON_PADDLE

	blocks: .byte

		0 0 0 0 0 0 0 1
		0 0 0 0 0 0 0 1
		0 0 0 0 0 0 0 1
		1 1 1 1 1 1 1 1
		1 0 0 0 0 0 0 1
		1 0 0 0 0 0 0 1
		1 0 0 0 0 0 0 1
		1 1 1 1 1 1 1 1
		1 0 0 0 0 0 0 1
		1 0 0 0 0 0 0 1
.text
.globl main

#-----------------------------------------

	# Main Game Loop

#-----------------------------------------

main:
	# initialize display
	li  a0, 15 # ms/frame
	li  a1, 1  # enable framebuffer
	li  a2, 1  # enable tilemap
	jal display_init

	jal load_graphics

	# change this to whatever color you want for the background.
	# alternatively, draw something on the framebuffer if you want
	# something more interesting than a plain color background!
	li t0, 0x335577
	sw t0, display_palette_ram

	# uncomment these lines to load another level.
	# change the la line to one of the levels from proj1_levels.asm.
	la  a0, test_level
	jal load_blocks

	jal draw_blocks
	
	# Centers paddle before main game loop
	li t0, 6400
	sw t0, paddle_x
	
	
	# Initialize ball position on paddle
	lw t0, paddle_x
	sw t0, ball_x
	li t0, PADDLE_Y
	li t1, BALL_HALFHEIGHT  
	sub t0, t0, t1
	sw t0, ball_y
	
	# Initialize ball velocity to 0
	sw zero, ball_vx
	sw zero, ball_vy

	_loop:
		jal update_paddle
		jal update_ball

		jal draw_paddle
		jal draw_ball
		#jal draw_hud

		jal display_finish_frame

		# comment this out to disable the single-frame stepping mode.
		# jal debug_do_framemode

		jal display_clear_auto_sprites
		jal display_clear_text_sprites
	
		# Check if game is over
		lw t0, game_over
		beq t0, 0, _loop
		beq t0, 1, _game_over_loop
		
		
		_game_over_loop:
    		jal show_game_over_message  
		    jal display_finish_frame
		    j _game_over_loop  # Keep looping to show game-over screen

#-----------------------------------------

	# Load GUI Elements

#-----------------------------------------

load_graphics:
push ra
	jal load_game_graphics
	jal load_nes_font_sprite

	# text sprites will be 0-63 (so they're on top)
	li a0, 0
	li a1, 64
	jal display_set_text_sprites

	# normal sprites will be 64-255
	li a0, 64
	li a1, 255
	jal display_set_auto_sprites
pop ra
jr ra

#-----------------------------------------

show_game_over_message:
push ra
	li a0, 2
	li a1, 60
	lstr a2, "		ALL DONE :)"
	jal display_draw_text_sprites

	jal display_finish_frame
pop ra
jr ra

#-----------------------------------------

debug_do_framemode:
push ra
	lw t0, debug_framemode
	beq t0, 0, _normal
		_wait:
			jal display_finish_frame
			display_is_key_pressed t0, KEY_R
			beq t0, 0, _endif_r
				sw zero, debug_framemode
				j _endif
			_endif_r:
		display_is_key_pressed t0, KEY_F
		beq t0, 0, _wait
	j _endif
	_normal:
		display_is_key_pressed t0, KEY_R
		beq t0, 0, _endif
			li t0, 1
			sw t0, debug_framemode
			j _wait
	_endif:
pop ra
jr ra

#------------------------------------------------------------------------------------------------

	# Block Logic

#------------------------------------------------------------------------------------------------

# a0 = address of level data
load_blocks:
push ra
	# dead simple, just loop for N_BLOCKS bytes and copy over
	li t0, 0
	_loop:
		lb t1, (a0)
		sb t1, blocks(t0)
		add a0, a0, 1
	add t0, t0, 1
	blt t0, N_BLOCKS, _loop

	# then draw em
	jal draw_blocks
pop ra
jr ra

#------------------------------------------------------------------------------------------------
	
	# Paddle Logic
	
#------------------------------------------------------------------------------------------------

# Update paddle position based on mouse input
update_paddle:
push ra
    # Read current mouse X position
    lw t0, display_mouse_x
    
    # Check if mouse is within display bounds (0-127)
    bltz t0, _check_launch #  branch less than 0
    li t1, 127
    bgt t0, t1, _check_launch
    
    # Convert mouse position from screen coordinates to fixed-point
    li t1, SCALE
    mul a0, t0, t1
    
    # Clamp to valid range
    jal paddle_clamp_x
    
    # Update paddle_x
    sw v0, paddle_x
    
_check_launch:
    # Check if ball is on paddle
    lw t0, ball_state
    li t1, STATE_ON_PADDLE
    bne t0, t1, _done
    
    # Check for mouse click to launch ball
    lw t0, display_mouse_pressed
    li t1, MOUSE_LBUTTON
    beq t0, t1, _launch_ball
    j _done
    
_launch_ball:
    # Set ball state to moving
    li t0, STATE_MOVING
    sw t0, ball_state
    
    # Set initial velocity
    li t0, BALL_INITIAL_VX
    sw t0, ball_vx
    li t0, BALL_INITIAL_VY
    sw t0, ball_vy
    
_done:
pop ra
jr ra

# Ensure paddle_x stays within valid bounds
# a0 = proposed paddle_x position (in fixed-point)
# v0 = adjusted paddle_x position (in fixed-point)
paddle_clamp_x:
    # Check minimum boundary
    li t0, PADDLE_MIN_X
    bge a0, t0, _check_max
        # If paddle_x < PADDLE_MIN_X, set to minimum
        move v0, t0
        j _done
        
    _check_max:
    # Check maximum boundary
    li t0, PADDLE_MAX_X
    ble a0, t0, _within_bounds
        # If paddle_x > PADDLE_MAX_X, set to maximum
        move v0, t0
        j _done
        
    _within_bounds:
    # If within bounds, keep original position
    move v0, a0
    
    _done:
jr ra

#------------------------------------------------------------------------------------------------
	
	# Ball Logic
	
#------------------------------------------------------------------------------------------------

update_ball:
push ra
    # Check ball state
    lw t0, ball_state
    li t1, STATE_ON_PADDLE
    bne t0, t1, _ball_moving
    
    # If on paddle, position it above paddle
    lw t0, paddle_x
    sw t0, ball_x
    
    li t0, PADDLE_Y
    li t1, BALL_HALFHEIGHT
    sub t0, t0, t1
    sw t0, ball_y
    j _done
    

    
_ball_moving:
    # Store current position in old_position
    lw t0, ball_x
    sw t0, ball_old_x
    
    lw t0, ball_y
    sw t0, ball_old_y
    
    # Update ball position based on velocity
    lw t0, ball_x
    lw t1, ball_vx
    add t0, t0, t1
    sw t0, ball_x
    
    lw t0, ball_y
    lw t1, ball_vy
    add t0, t0, t1
    sw t0, ball_y
    
    # Check for horizontal boundary collisions
    lw t0, ball_x
    li t1, BALL_HALFWIDTH
    sub t2, t0, t1    # t2 = left edge of ball
    li t3, BALL_MIN_X
    
    bge t2, t3, _check_right_boundary
        # Ball hit left boundary
        lw t0, ball_old_x
        sw t0, ball_x     # Restore X position
        lw t0, ball_vx
        neg t0, t0        # Negate X velocity
        sw t0, ball_vx
        
        j _check_vertical_boundaries
        
    _check_right_boundary:
	    add t2, t0, t1    # t2 = right edge of ball
	    li t3, BALL_MAX_X
	    ble t2, t3, _check_vertical_boundaries
	        # Ball hit right boundary
	        lw t0, ball_old_x
	        sw t0, ball_x     # Restore X position
	        lw t0, ball_vx
	        neg t0, t0        # Negate X velocity
	        sw t0, ball_vx
        
    _check_vertical_boundaries:
	    lw t0, ball_y
	    li t1, BALL_HALFHEIGHT
	    sub t2, t0, t1    # t2 = top edge of ball
	    li t3, BALL_MIN_Y
	    bge t2, t3, _check_paddle_collision
	        # Ball hit top boundary
	        lw t0, ball_old_y
	        sw t0, ball_y     # Restore Y position
	        lw t0, ball_vy
	        neg t0, t0        # Negate Y velocity (bounce)
	        sw t0, ball_vy
	        j _done
	    
    _check_paddle_collision:
	    # Only check paddle collision if ball is moving downward
	    lw t0, ball_vy
	    bgtz t0, _do_paddle_check  # ONLY proceed if moving downward
	    j _check_bottom_boundary   
    
    _do_paddle_check:
	    # Calculate ball bottom edge and paddle top
	    lw t0, ball_y
	    li t1, BALL_HALFHEIGHT
	    add t0, t0, t1         # t0 = ball bottom edge
	    li t1, PADDLE_Y        # t1 = paddle top edge
	    
	    # Check if ball bottom is at or below paddle top
	    blt t0, t1, _check_bottom_boundary  # Ball not reaching paddle yet
    
	    # Check if ball was above paddle in previous frame
	    lw t0, ball_old_y
	    li t1, BALL_HALFHEIGHT
	    add t0, t0, t1         # t0 = old ball bottom edge  
	    li t1, PADDLE_Y
	    bge t0, t1, _check_bottom_boundary  # Ball was already below paddle
    
	    # Ball is at paddle level -> check x position
	    lw t0, ball_x          # Ball center X
	    lw t1, paddle_x        # Paddle center X
	    li t2, PADDLE_HALFWIDTH
    
	    # Calculate paddle left and right edges
	    sub t3, t1, t2         # t3 = paddle left edge
	    blt t0, t3, _check_bottom_boundary  # Ball is left of paddle
	    
	    add t3, t1, t2         # t3 = paddle right edge
	    bgt t0, t3, _check_bottom_boundary  # Ball is right of paddle
	    
	    # Ball hit paddle -> 'bounce'
		jal ball_bounce_paddle
	    j _done
    
    _check_bottom_boundary:
	    lw t0, ball_y
	    li t1, BALL_HALFHEIGHT
	    add t2, t0, t1         # t2 = bottom edge of ball
	    li t3, BALL_MAX_Y
	    ble t2, t3, _check_block_collision # if not on bottom check for broken blocks
	        
	        # Ball hit bottom boundary, reset to paddle
	        li t0, STATE_ON_PADDLE
	        sw t0, ball_state
	        j _done
        
    _check_block_collision:
        
 #--------------------------------------------------------------------------      
        
    # Collision Logic
    
 #--------------------------------------------------------------------------         

	push s0
	push s1
	
	    # Save current velocities for later comparison -> avoids register corruption
	    lw s0, ball_vx
	    lw s1, ball_vy
	
	    # Check top edge of ball
	    lw a0, ball_x
	    lw a1, ball_y
	    li t0, BALL_HALFHEIGHT
	    sub a1, a1, t0
	    jal check_block_collision
	    
	    # If collision occurred -> reverse y velo
	    beqz v0, _check_bottom
	    lw t0, ball_vy
	    bgez t0, _check_bottom  # Skip if not moving up
	    neg t0, t0
	    sw t0, ball_vy
	    
	_check_bottom:
	    lw a0, ball_x
	    lw a1, ball_y
	    li t0, BALL_HALFHEIGHT
	    add a1, a1, t0
	    jal check_block_collision
	    
	    beqz v0, _check_left
	    lw t0, ball_vy
	    blez t0, _check_left  # Skip if not moving down
	    neg t0, t0
	    sw t0, ball_vy
	    
	_check_left:
	    lw a0, ball_x
	    li t0, BALL_HALFWIDTH
	    sub a0, a0, t0
	    lw a1, ball_y
	    jal check_block_collision
	    
	    # If collision occurred, reverse X velocity if moving left
	    beqz v0, _check_right
	    lw t0, ball_vx
	    bgez t0, _check_right  # Skip if not moving left
	    neg t0, t0
	    sw t0, ball_vx
	    
	_check_right:
	    lw a0, ball_x
	    li t0, BALL_HALFWIDTH
	    add a0, a0, t0
	    lw a1, ball_y
	    jal check_block_collision
	    
	    # If collision occurred, reverse X velocity if moving right
	    beqz v0, _collision_check_done
	    lw t0, ball_vx
	    blez t0, _collision_check_done  # Skip if not moving right
	    neg t0, t0
	    sw t0, ball_vx
	
	_collision_check_done:
	pop s1
	pop s0
	    
    
_done:
pop ra
jr ra


ball_bounce_paddle:
push ra
    # Restore old Y position
    lw t0, ball_old_y
    sw t0, ball_y
    
    # Compute delta X between ball and paddle
    lw t0, ball_x
    lw t1, paddle_x
    sub t0, t0, t1     # t0 = ball_x - paddle_x
    
	# Store sign of delta X
	li t2, 0           # Default: assume delta X is not negative
	bgez t0, continue_code
	li t2, 1           # Set t2 to 1 if delta X is negative
	continue_code:
   	
    # Get absolute value
    abs t0, t0         # t0 = abs(delta X)
    
    # Remap to angle [0, 75]
    li t1, 75
    mul t0, t0, t1     # t0 = delta X * 75
    li t1, PADDLE_HALFWIDTH
    div t0, t0, t1     # t0 = (delta X * 75) / PADDLE_HALFWIDTH
    
    # Max angle = 75 degrees
    li t1, 75
    ble t0, t1, _angle_ok
    move t0, t1

_angle_ok:
    
    # Get sine and cosine
    move a0, t0
    jal sin_cos        # v0 = sine, v1 = cosine
    
    # Multiply by (√2, -√2) = (14142, -14142) in fixed point
    li t0, 14142
    mul v0, v0, t0     # X component
    li t0, -14142
    mul v1, v1, t0     # Y component
    
    # Divide by 1000000 to get back to 2 decimal places
    li t0, 1000000
    div v0, v0, t0
    div v1, v1, t0
    
    # If delta X was negative, negate X component
    beqz t2, _skip_negate
    neg v0, v0

_skip_negate:
    
    # Set as ball velocity
    sw v0, ball_vx
    sw v1, ball_vy
    
pop ra
jr ra

#--------------------------------------------------------------------------      

		# Helper function for collsion checking
    
#--------------------------------------------------------------------------      
          
    # a0 = x coordinate to check (in fixed-point format)
	# a1 = y coordinate to check (in fixed-point format)
	# v0 = 1 if collision occurred, 0 if not
	check_block_collision:
	push ra
	    # Save arguments to free up a0 and a1 for get_block
	    move t6, a0
	    move t7, a1
	    
	    # Convert to pixel coordinates
	    div a0, a0, SCALE
	    div a1, a1, SCALE
	    
	    # Check if there's a block at this position
	    jal get_block
	    
	    # If empty or out of bounds, no collision
	    beq v0, BLOCK_EMPTY, _no_collision
	    bltz v1, _no_collision
	    
	    # Destroy the block
	    move a0, v1
	    jal destroy_block
	    
	    # Return collision occurred
	    li v0, 1
	    pop ra
	    jr ra
	    
	_no_collision:
	    li v0, 0
	    pop ra
	    jr ra
       

#-------------------------------------------------------------------
	
	# Drawing
	
#-------------------------------------------------------------------

draw_blocks:
	push ra
	# Outer loop instances
	li s0, 0            	# row index
	li t0, BLOCK_ROWS   	# TOTAL ROWS
	
	# outer loop
	_outerLoop:
		bge s0, t0, _endOuter
	    
	    #inner loop
	    li s1, 0        	# column index
	    li t1, BLOCK_COLS 	# TOTAL COLS
    
    _innerLoop:
    bge s1, t1, _endInner
        
        # int block_type = blocks[row * BLOCK_COLS + col];
        mul t2, s0, t1
        add t2, t2, s1
        la t3, blocks
        add t3, t3, t2
        lb t4, 0(t3)	#block_type == t4
        
        # if(block_type != BLOCK_EMPTY)
        beq t4, BLOCK_EMPTY, _skipBlock
            
            # flags = block_palette_starts[block_type - 1];
            add t5, t4, -1 # t5 == block_type[t4 - 1]
            la t2, block_palette_starts  # reuse t2
            add t2, t2, t5
            lb t3, 0(t2)   # reuse t3 for flags
            
            # First tile
            move a0, s1
            mul a0, a0, 2  # a0 = col*2
            move a1, s0    # a1 = row
            li a2, BLOCK_TILE
            move a3, t3    # a3 = flags
            jal display_set_tile
            
            # Second tile
            move a0, s1
            mul a0, a0, 2
            addi a0, a0, 1 # a0 = col*2 + 1
            move a1, s0    # a1 = row
            li a2, BLOCK_TILE
            addi a2, a2, 1 # a2 = BLOCK_TILE + 1
            move a3, t3    # a3 = flags
            jal display_set_tile
            
            j _continue
            
        _skipBlock:
            # First empty tile
            move a0, s1
            mul a0, a0, 2  # a0 = col*2
            move a1, s0    # a1 = row
            li a2, EMPTY_TILE
            li a3, 0
            jal display_set_tile
            
            # Second empty tile
            move a0, s1
            mul a0, a0, 2
            add a0, a0, 1 # a0 = col*2 + 1
            move a1, s0    # a1 = row 
            li a2, EMPTY_TILE
            li a3, 0
            jal display_set_tile
            
        _continue:
        # Increment column and loop back
        add s1, s1, 1
        j _innerLoop
        
    _endInner:
    # Increment row and loop back
    add s0, s0, 1
    j _outerLoop
    
_endOuter:
pop ra
jr ra

#-------------------------------------------------------------------

	# Breaking Blocks

#-------------------------------------------------------------------


# a0 = x cord
# a1 = y cord
# v0 = block type at location
# v1 = index into blocks array, or -1 if outside
get_block:

	# Convert pixel coords to row/column
	div t0, a0, BLOCK_W		# t0 = col = ball_x / BLOCK_W
	div t1, a1, BLOCK_H		# t1 = row = ball_y / BLOCK_H
	
	# Check if row/col are within bounds
	bltz t0, _oob		# col < 0
	bltz t1, _oob		# row < 0
	
	
	# Calculate index = (row * BLOCK_COLS) + col
	mul t2, t1, BLOCK_COLS
	add t2, t2, t0		# t2 = index
	
	# Check if index is in bounds
	li t3, N_BLOCKS
	bge t2, t3, _oob	# index >= N_BLOCKS
	
	# Get block type
	la t3, blocks
	add t3, t3, t2
	lb v0, 0(t3)		# v0 = blocks[index]
	
	# Return index
	move v1, t2
	jr ra
	
# Out of bounds loop
_oob:
	# Return BLOCK_EMPTY and -1
	li v0, BLOCK_EMPTY
	li v1, -1
	jr ra
	

# Destroying blocks at index
# a0 = index of block to destroy
destroy_block:
    # Check if index is valid
    bltz a0, _noBreak      # If a0 < 0, do nothing
    li t0, N_BLOCKS
    bge a0, t0, _noBreak   # If a0 >= N_BLOCKS, do nothing
    
    # Set blocks[a0] = BLOCK_EMPTY
    la t0, blocks
    add t0, t0, a0
    li t1, BLOCK_EMPTY
    sb t1, 0(t0)
    
    # Redraw blocks to show the update
    push ra
    jal draw_blocks
    
    # Check if all blocks are destroyed
    jal check_all_blocks_destroyed
    pop ra

_noBreak:
    jr ra

    # Check if all blocks have been destroyed
	# If all blocks are BLOCK_EMPTY, sets game_over to 1
	check_all_blocks_destroyed:
	    la t0, blocks      # Address of blocks array
	    li t1, 0           # Block counter
	    
	check_loop:
	    lb t2, 0(t0)       # Load block type at current index
	    bne t2, BLOCK_EMPTY, _return_early  # If any non-empty block found, return
	    
	    add t0, t0, 1     # Move to next block
	    add t1, t1, 1     # Increment counter
	    blt t1, N_BLOCKS, check_loop  # Continue if more blocks to check
	    
	    # If we get here, all blocks are cleared
	    li t0, 1
	    sw t0, game_over   # Set game_over flag
	   
	    
	_return_early:
	    jr ra
    

#-------------------------------------------------------------------

	# Redrawing GUI Elemets after updates

#-------------------------------------------------------------------

draw_paddle:
push ra
push s0

    li s0, SCALE  # s0 will preserve SCALE's value across function calls
    
    
    # display_draw_sprite((paddle_x - PADDLE_HALFWIDTH) / SCALE), PADDLE_Y / SCALE , PADDLE_TILE_LEFT , PADDLE_FLAGS)
    lw a0, paddle_x
    li t0, PADDLE_HALFWIDTH
    sub a0, a0, t0
    div a0, a0, s0
    
    li t0, PADDLE_Y
    div a1, t0, s0
    li a2, PADDLE_TILE_LEFT
    li a3, PADDLE_FLAGS
    jal display_draw_sprite
    
    # display_draw_sprite((paddle_x - 400) / SCALE), PADDLE_Y / SCALE , PADDLE_TILE_MID , PADDLE_FLAGS)
    lw a0, paddle_x
    li t0, 400
    sub a0, a0, t0
    div a0, a0, s0
    
    li t0, PADDLE_Y
    div a1, t0, s0
    li a2, PADDLE_TILE_MID
    li a3, PADDLE_FLAGS
    jal display_draw_sprite
    
    # display_draw_sprite((paddle_x + 400) / SCALE), PADDLE_Y / SCALE , PADDLE_TILE_RIGHT , PADDLE_FLAGS)
    lw a0, paddle_x
    li t0, 400
    add a0, a0, t0
    div a0, a0, s0
    
    li t0, PADDLE_Y
    div a1, t0, s0
    li a2, PADDLE_TILE_RIGHT
    li a3, PADDLE_FLAGS
    jal display_draw_sprite
    
pop s0
pop ra
jr ra

#-----------------------------------------

draw_ball:
push ra
push s0
    # Save SCALE in a saved register
    li s0, SCALE
    
    # Draw the ball sprite
    lw a0, ball_x
    li t0, BALL_HALFWIDTH
    sub a0, a0, t0
    div a0, a0, s0
    
    lw a1, ball_y
    li t0, BALL_HALFHEIGHT
    sub a1, a1, t0
    div a1, a1, s0
    
    li a2, BALL_TILE
    li a3, BALL_FLAGS
    jal display_draw_sprite
pop s0
pop ra
jr ra

#-----------------------------------------

#draw_hud:
#push ra
#	li a0, 1
#	li a1, 1
#	lw a2, paddle_x
#	jal display_draw_int_sprites
#pop ra
#jr ra
