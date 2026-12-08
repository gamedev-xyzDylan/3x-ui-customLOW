package service

import "golang.org/x/sys/windows"

// Bind failures on Windows carry Winsock error codes.
const (
	bindErrAddressInUse        = windows.WSAEADDRINUSE
	bindErrAddressNotAvailable = windows.WSAEADDRNOTAVAIL
	bindErrAccessDenied        = windows.WSAEACCES
)
