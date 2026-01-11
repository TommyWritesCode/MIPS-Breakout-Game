# MIPS Breakout Game

A breakout (brick breaker) game implementation in MIPS assembly language.

## Overview

This project implements a fully functional breakout game using MIPS assembly. The game runs on the MARS MIPS simulator with bitmap display support.

## Features

- Ball physics with velocity and collision detection
- Paddle control for player interaction
- Block grid system with collision handling
- Graphics rendering using bitmap display
- Custom font rendering for text display
- Multiple game states (ball on paddle, ball in motion, game over)

## Technical Implementation

- **Graphics**: Custom bitmap display routines with NES-style font
- **Physics**: Sine/cosine lookup tables for ball movement
- **Game Logic**: State machine for ball behavior and collision detection
- **Display**: 2D rendering system with sprite-based graphics

## Files

- `thn44_proj1.asm` - Main game logic and loop
- `display_2254_0205.asm` - Display driver and rendering routines
- `proj1_graphics.asm` - Graphics primitives and drawing functions
- `proj1_constants.asm` - Game constants and configuration
- `proj1_levels.asm` - Level/block layout definitions
- `proj1_sincos.asm` - Trigonometric lookup tables
- `proj1_nesfont.asm` - Font data for text rendering

## Running the Game

1. Open MARS MIPS simulator
2. Configure Tools > Bitmap Display (see game constants for display settings)
3. Load `thn44_proj1.asm`
4. Assemble and run

## Course Information

Created as part of CS 447 - Computer Organization and Assembly Language at the University of Pittsburgh.
