package main

import (
	"syscall"
	"unsafe"
)

// After the game exits there is no Settings panel left to report a failure.
func alert(message string) {
	title, _ := syscall.UTF16PtrFromString("Lion Slayer update")
	text, _ := syscall.UTF16PtrFromString(message)
	syscall.NewLazyDLL("user32.dll").NewProc("MessageBoxW").Call(0, uintptr(unsafe.Pointer(text)), uintptr(unsafe.Pointer(title)), 0x10)
}
