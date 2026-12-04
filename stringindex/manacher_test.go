package stringindex

import "testing"

func TestManacherLongestAndPalindromeQueries(t *testing.T) {
	tests := []struct {
		text        string
		start, size int
	}{
		{"babad", 0, 3},
		{"cbbd", 1, 2},
		{"aaaa", 0, 4},
		{"abc", 0, 1},
		{"", 0, 0},
		{"\x00\xff\x00x", 0, 3},
	}
	for _, test := range tests {
		t.Run(test.text, func(t *testing.T) {
			index := NewManacher(test.text)
			if start, length := index.Longest(); start != test.start || length != test.size {
				t.Fatalf("Longest() = (%d, %d), want (%d, %d)", start, length, test.start, test.size)
			}
			if !index.IsPalindrome(test.start, test.start+test.size) {
				t.Fatalf("longest range [%d, %d) is not reported as a palindrome", test.start, test.start+test.size)
			}
		})
	}

	index := NewManacher("abc")
	for _, query := range [][2]int{{-1, 0}, {0, 4}, {2, 1}} {
		if index.IsPalindrome(query[0], query[1]) {
			t.Fatalf("IsPalindrome(%d, %d) accepted an invalid range", query[0], query[1])
		}
	}
	if !index.IsPalindrome(2, 2) {
		t.Fatal("empty in-bounds range is not a palindrome")
	}
}

func TestManacherAgainstNaiveExhaustive(t *testing.T) {
	word := func(code, length int) string {
		bytes := make([]byte, length)
		for i := range bytes {
			bytes[i] = byte(code % 3)
			code /= 3
		}
		return string(bytes)
	}
	isPalindrome := func(text string, start, end int) bool {
		for left, right := start, end-1; left < right; left, right = left+1, right-1 {
			if text[left] != text[right] {
				return false
			}
		}
		return true
	}

	for textLength, textCount := 0, 1; textLength <= 7; textLength, textCount = textLength+1, textCount*3 {
		for textCode := 0; textCode < textCount; textCode++ {
			text := word(textCode, textLength)
			index := NewManacher(text)
			wantStart, wantLength := 0, 0
			for start := 0; start <= textLength; start++ {
				for end := start; end <= textLength; end++ {
					want := isPalindrome(text, start, end)
					if got := index.IsPalindrome(start, end); got != want {
						t.Fatalf("text=%v range=[%d,%d): got %v, want %v", []byte(text), start, end, got, want)
					}
					length := end - start
					if want && (length > wantLength || length == wantLength && start < wantStart) {
						wantStart, wantLength = start, length
					}
				}
			}
			if start, length := index.Longest(); start != wantStart || length != wantLength {
				t.Fatalf("text=%v Longest() = (%d, %d), want (%d, %d)", []byte(text), start, length, wantStart, wantLength)
			}
		}
	}
}
