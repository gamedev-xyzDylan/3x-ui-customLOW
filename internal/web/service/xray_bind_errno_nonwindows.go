//go:build !windows

package service

import "syscall"

const (
	bindErrAddressInUse        = syscall.EADDRINUSE
	bindErrAddressNotAvailable = syscall.EADDRNOTAVAIL
	bindErrAccessDenied        = syscall.EACCES
)
