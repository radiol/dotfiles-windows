#Requires AutoHotkey v2.0
#SingleInstance Force

; 無変換 -> IME オフ, 変換 -> IME オン (Mac の 英数 / かな と同じ動き)
; キー自体はアプリに渡さない. 渡すとターミナルでは NUL 文字になり,
; PowerShell では "@" が入力されてしまう.
vk1D::SetImeOpen(false)
vk1C::SetImeOpen(true)

SetImeOpen(open) {
    hwnd := WinExist("A")
    if !hwnd
        return
    ; フォーカスのある部品に送る (ターミナルやブラウザで必要)
    info := Buffer(A_PtrSize = 8 ? 72 : 48, 0)
    NumPut("UInt", info.Size, info, 0)
    if DllCall("GetGUIThreadInfo", "UInt", 0, "Ptr", info) {
        focused := NumGet(info, A_PtrSize = 8 ? 16 : 12, "Ptr")
        if focused
            hwnd := focused
    }
    imeWnd := DllCall("imm32\ImmGetDefaultIMEWnd", "Ptr", hwnd, "Ptr")
    if !imeWnd
        return
    ; WM_IME_CONTROL = 0x283, IMC_SETOPENSTATUS = 0x006
    ; 相手が応答しないときに固まらないよう, 500ms で諦める
    ; SMTO_ABORTIFHUNG = 0x2
    result := 0
    DllCall("SendMessageTimeout", "Ptr", imeWnd, "UInt", 0x283, "Ptr", 0x006, "Ptr", open
        , "UInt", 0x2, "UInt", 500, "Ptr*", &result)
}
