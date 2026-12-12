package auth

import "example.com/sample/internal/text"

func Valid(user, password string) bool {
	return text.Normalize(user) != "" && password != ""
}
