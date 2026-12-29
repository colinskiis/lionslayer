//go:build !windows

package main

import "log"

func alert(message string) { log.Print(message) }
