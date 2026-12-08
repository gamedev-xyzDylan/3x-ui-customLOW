package config

import (
	"fmt"
	"os"
	"regexp"
	"strings"
)

var releaseRepositoryPattern = regexp.MustCompile(`^[a-z0-9][a-z0-9-]*/[a-z0-9_.-]+$`)

// GetReleaseRepository returns the explicitly configured custom GitHub repository.
func GetReleaseRepository() (string, error) {
	repository := strings.ToLower(os.Getenv("XUI_RELEASE_REPOSITORY"))
	_, name, _ := strings.Cut(repository, "/")
	if !releaseRepositoryPattern.MatchString(repository) || name == "." || name == ".." || repository == "mhsanaei/3x-ui" {
		return "", fmt.Errorf("set XUI_RELEASE_REPOSITORY to the custom GitHub release repository (owner/repo)")
	}
	return repository, nil
}
