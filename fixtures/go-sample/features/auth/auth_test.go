package auth

import "testing"

func TestValid(t *testing.T) {
	cases := []struct {
		user, password string
		want           bool
	}{
		{"alice", "pw", true},
		{"  ", "pw", false},
		{"alice", "", false},
	}
	for _, c := range cases {
		if got := Valid(c.user, c.password); got != c.want {
			t.Errorf("Valid(%q, %q) = %v, want %v", c.user, c.password, got, c.want)
		}
	}
}
