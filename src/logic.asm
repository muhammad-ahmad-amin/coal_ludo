; Game logic procedures

; Check if a specific piece can move
; Input: ebx=player(0-3), edi=piece(0-3), diceValue
; Output: eax = 1 if can move, 0 if not
CanPieceMove PROC
    mov eax, ebx
    shl eax, 2
    add eax, edi
    mov ecx, pieces[eax*4]   ; current position

    ; Finished?
    cmp ecx, PIECE_FINISHED
    jge @@no

    ; At home? Need a 6
    cmp ecx, PIECE_HOME
    jne @@notHome
    cmp diceValue, 6
    jne @@no
    jmp @@yes

@@notHome:
    ; In home column (51-56)?
    cmp ecx, 51
    jl @@onTrack
    ; Need: pos + dice <= 57
    mov eax, ecx
    add eax, diceValue
    cmp eax, 57
    jg @@no
    jmp @@yes

@@onTrack:
    ; On main track (0-50)
    mov eax, ecx
    add eax, diceValue
    cmp eax, 57
    jg @@no
    ; OK to move
    jmp @@yes

@@yes:
    mov eax, 1
    ret
@@no:
    xor eax, eax
    ret
CanPieceMove ENDP

; Find all pieces current player can move
FindMovable PROC
    push ebx
    push edi
    mov movableCount, 0
    mov movableFlags[0], 0
    mov movableFlags[4], 0
    mov movableFlags[8], 0
    mov movableFlags[12], 0

    mov ebx, currentPlayer
    xor edi, edi
@@loop:
    cmp edi, 4
    jge @@done
    call CanPieceMove
    mov movableFlags[edi*4], eax
    add movableCount, eax
    inc edi
    jmp @@loop
@@done:
    pop edi
    pop ebx
    ret
FindMovable ENDP

; Execute move for a piece
; Input: ebx=player(0-3), edi=piece(0-3)
DoMove PROC
    LOCAL pieceIdx:DWORD, oldPos:DWORD, newPos:DWORD
    LOCAL absPos:DWORD

    mov eax, ebx
    shl eax, 2
    add eax, edi
    mov pieceIdx, eax
    mov ecx, pieces[eax*4]
    mov oldPos, ecx

    ; Home -> start position
    cmp ecx, PIECE_HOME
    jne @@notFromHome
    mov pieces[eax*4], 0     ; relative position 0 = start
    ; Print message
    mov ecx, 2
    mov edx, 42
    call SetPos
    mov eax, CLR_GREEN
    call SetColor
    mov esi, offset szPieceOut
    call PrintStr
    ; Check capture at start
    mov eax, pieceIdx
    mov ecx, pieces[eax*4]
    jmp @@checkCapture

@@notFromHome:
    ; Calculate new position
    mov eax, ecx
    add eax, diceValue
    mov newPos, eax

    ; Check if finished
    cmp eax, 57
    jne @@notFinish
    mov eax, pieceIdx
    mov pieces[eax*4], PIECE_FINISHED
    mov ecx, 2
    mov edx, 42
    call SetPos
    mov eax, CLR_MAGENTA
    call SetColor
    mov esi, offset szFinished
    call PrintStr
    jmp @@moveEnd

@@notFinish:
    ; Check entering home column
    cmp eax, 51
    jl @@normalMove
    ; Entering or advancing in home column
    mov edx, pieceIdx
    mov pieces[edx*4], eax
    cmp oldPos, 51
    jge @@alreadyInCol
    ; Just entered home column
    mov ecx, 2
    mov edx, 42
    call SetPos
    mov eax, CLR_CYAN
    call SetColor
    mov esi, offset szEnterHome
    call PrintStr
    jmp @@moveEnd
@@alreadyInCol:
    jmp @@moveEnd

@@normalMove:
    ; Normal track move
    mov edx, pieceIdx
    mov pieces[edx*4], eax
    mov ecx, eax             ; ecx = new relative position

@@checkCapture:
    ; Convert to absolute: (startPos[player] + relPos) % 52
    push ecx
    mov eax, startPos[ebx*4]
    add eax, ecx
    xor edx, edx
    push ebx
    mov ebx, TRACK_LEN
    div ebx
    pop ebx
    mov absPos, edx          ; absolute position
    pop ecx

    ; Check if safe spot
    mov eax, absPos
    call IsSafeSpot
    cmp eax, 1
    je @@moveEnd

    ; Check all opponent pieces for capture
    push ebx
    push edi
    xor ecx, ecx             ; opponent player
@@capLoop:
    cmp ecx, numPlayers
    jge @@capDone
    cmp ecx, ebx              ; skip self
    je @@capNext

    xor edx, edx              ; opponent piece
@@capInner:
    cmp edx, 4
    jge @@capNext
    push ecx
    push edx
    ; Get opponent piece position
    mov eax, ecx
    shl eax, 2
    add eax, edx
    mov edi, pieces[eax*4]
    ; Must be on track (0-50)
    cmp edi, PIECE_HOME
    je @@capSkip
    cmp edi, 51
    jge @@capSkip
    ; Convert opponent to absolute
    push eax
    mov eax, startPos[ecx*4]
    add eax, edi
    push ebx
    xor edx, edx
    mov ebx, TRACK_LEN
    div ebx
    pop ebx
    ; edx = opponent absolute pos
    pop eax
    cmp edx, absPos
    jne @@capSkip
    ; CAPTURE! Send opponent home
    mov pieces[eax*4], PIECE_HOME
    ; Print capture message
    push eax
    push ecx
    mov ecx, 2
    mov edx, 43
    call SetPos
    mov eax, CLR_RED
    call SetColor
    mov esi, offset szCapture
    call PrintStr
    pop ecx
    pop eax
    pop edx
    pop ecx
    jmp @@capDone

@@capSkip:
    pop edx
    pop ecx
    inc edx
    jmp @@capInner

@@capNext:
    inc ecx
    jmp @@capLoop

@@capDone:
    pop edi
    pop ebx

@@moveEnd:
    ret
DoMove ENDP

; Check if current player has all pieces finished
; Output: eax = 1 if won
CheckWin PROC
    mov eax, currentPlayer
    shl eax, 2              ; player * 4
    xor ecx, ecx
    xor edx, edx            ; finished count
@@loop:
    cmp ecx, 4
    jge @@check
    push ecx
    add ecx, eax
    cmp pieces[ecx*4], PIECE_FINISHED
    pop ecx
    jne @@notDone
    inc edx
@@notDone:
    inc ecx
    jmp @@loop
@@check:
    cmp edx, 4
    jne @@no
    mov eax, 1
    ret
@@no:
    xor eax, eax
    ret
CheckWin ENDP