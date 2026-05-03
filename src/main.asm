; Main game loop

main PROC
    ; Get console handles
    invoke GetStdHandle, STD_OUTPUT_HANDLE
    mov hOut, eax
    invoke GetStdHandle, STD_INPUT_HANDLE
    mov hIn, eax

    ; Set console title
    invoke SetConsoleTitle, offset szTitle+2

    ; Seed random
    invoke GetTickCount
    mov randSeed, eax

@@startMenu:
    call ClearScreen
    mov eax, CLR_CYAN
    call SetColor
    mov esi, offset szTitle
    call PrintStr

    mov eax, CLR_WHITE
    call SetColor
    mov esi, offset szSelPlayers
    call PrintStr

    call GetChar
    sub al, '0'
    cmp al, 2
    jl @@badChoice
    cmp al, 4
    jg @@badChoice
    movzx eax, al
    mov numPlayers, eax
    jmp @@initGame

@@badChoice:
    mov eax, CLR_RED
    call SetColor
    mov esi, offset szInvalid
    call PrintStr
    call WaitEnter
    jmp @@startMenu

@@initGame:
    ; Reset all pieces to home
    xor ecx, ecx
@@resetLoop:
    cmp ecx, 16
    jge @@resetDone
    mov pieces[ecx*4], PIECE_HOME
    inc ecx
    jmp @@resetLoop
@@resetDone:
    mov currentPlayer, 0
    mov gameOver, 0
    mov consecutiveSixes, 0
    mov diceValue, 0

;; ═══════ GAME LOOP ═══════
@@gameLoop:
    call ClearScreen
    call DrawBoard
    call DrawStatus

    ;; Prompt to roll
    mov ecx, 2
    mov edx, 41
    call SetPos
    mov eax, currentPlayer
    mov eax, playerColors[eax*4]
    call SetColor
    mov eax, currentPlayer
    mov esi, szColors[eax*4]
    call PrintStr

    mov eax, CLR_GRAY
    call SetColor
    mov esi, offset szPressRoll
    call PrintStr
    call WaitEnter

    ;; Roll dice
    call RandNum
    mov diceValue, eax

    ;; Redraw with dice value
    call ClearScreen
    call DrawBoard
    call DrawStatus

    ;; Show rolled value
    mov ecx, 2
    mov edx, 41
    call SetPos
    mov eax, CLR_WHITE
    call SetColor
    mov esi, offset szRolled
    call PrintStr
    mov eax, diceValue
    call PrintNum

    ;; Check 3 consecutive sixes
    cmp diceValue, 6
    jne @@notSix
    inc consecutiveSixes
    cmp consecutiveSixes, 3
    jl @@checkMoves
    ;; 3 sixes - lose turn
    mov ecx, 2
    mov edx, 42
    call SetPos
    mov eax, CLR_RED
    call SetColor
    mov esi, offset szThreeSixes
    call PrintStr
    call WaitEnter
    mov consecutiveSixes, 0
    jmp @@nextTurn
@@notSix:
    mov consecutiveSixes, 0

@@checkMoves:
    ;; Find movable pieces
    call FindMovable
    cmp movableCount, 0
    jne @@hasMove

    ;; No valid moves
    mov ecx, 2
    mov edx, 42
    call SetPos
    mov eax, CLR_YELLOW
    call SetColor
    mov esi, offset szNoMoves
    call PrintStr
    call WaitEnter
    jmp @@afterMove

@@hasMove:
    ;; If only 1 movable, auto-select
    cmp movableCount, 1
    jne @@selectPiece
    ;; Find the one movable piece
    xor edi, edi
@@findOne:
    cmp movableFlags[edi*4], 1
    je @@doAutoMove
    inc edi
    jmp @@findOne
@@doAutoMove:
    mov ebx, currentPlayer
    call DoMove
    jmp @@checkWin

@@selectPiece:
    ;; Show which pieces can move
    mov ecx, 2
    mov edx, 42
    call SetPos
    mov eax, CLR_WHITE
    call SetColor

    ;; Show movable piece numbers
    push offset szSelectPc
    pop esi
    call PrintStr

    ;; Show available: (1) (2) etc
    xor ecx, ecx
@@showMovable:
    cmp ecx, 4
    jge @@getChoice
    cmp movableFlags[ecx*4], 1
    jne @@skipShow
    push ecx
    mov eax, ecx
    inc eax
    add eax, '0'
    push eax
    call crt_putchar
    add esp, 4
    push ' '
    call crt_putchar
    add esp, 4
    pop ecx
@@skipShow:
    inc ecx
    jmp @@showMovable

@@getChoice:
    ;; Read choice
    mov ecx, 2
    mov edx, 43
    call SetPos
    mov esi, offset szSelectPc
    call PrintStr
    call GetChar
    sub al, '1'              ; convert to 0-based
    cmp al, 0
    jl @@badPiece
    cmp al, 3
    jg @@badPiece
    movzx edi, al
    ;; Check if this piece is movable
    cmp movableFlags[edi*4], 1
    jne @@badPiece
    ;; Move it
    mov ebx, currentPlayer
    call DoMove
    jmp @@checkWin

@@badPiece:
    mov ecx, 2
    mov edx, 44
    call SetPos
    mov eax, CLR_RED
    call SetColor
    mov esi, offset szCantMove
    call PrintStr
    call WaitEnter
    ;; Re-draw and retry
    call ClearScreen
    call DrawBoard
    call DrawStatus
    ;; Re-show rolled
    mov ecx, 2
    mov edx, 41
    call SetPos
    mov eax, CLR_WHITE
    call SetColor
    mov esi, offset szRolled
    call PrintStr
    mov eax, diceValue
    call PrintNum
    jmp @@selectPiece

@@checkWin:
    call WaitEnter
    call CheckWin
    cmp eax, 1
    jne @@afterMove

    ;; WINNER!
    call ClearScreen
    call DrawBoard
    call DrawStatus
    mov ecx, 10
    mov edx, 20
    call SetPos
    mov eax, CLR_WHITE
    call SetColor
    mov esi, offset szWinner
    call PrintStr
    mov eax, currentPlayer
    mov eax, playerColors[eax*4]
    call SetColor
    mov eax, currentPlayer
    mov esi, szColors[eax*4]
    call PrintStr
    mov eax, CLR_WHITE
    call SetColor
    mov esi, offset szWinEnd
    call PrintStr

    ;; Play again?
    mov esi, offset szPlayAgain
    call PrintStr
    call GetChar
    or al, 20h              ; lowercase
    cmp al, 'y'
    je @@startMenu
    invoke ExitProcess, 0

@@afterMove:
    ;; Extra turn on 6
    cmp diceValue, 6
    jne @@nextTurn
    ;; Print extra turn message
    mov ecx, 2
    mov edx, 44
    call SetPos
    mov eax, CLR_YELLOW
    call SetColor
    mov esi, offset szExtraTurn
    call PrintStr
    jmp @@gameLoop

@@nextTurn:
    mov eax, currentPlayer
    inc eax
    xor edx, edx
    div numPlayers
    mov currentPlayer, edx
    mov consecutiveSixes, 0
    jmp @@gameLoop

main ENDP