module github.com/usadamasa/japanese-writer

// net/http と encoding/json の脆弱性は go1.27.5 で修正された。toolchain 行は GOTOOLCHAIN=local で効かないので、
// go 行を下限にして利用者の手元のビルドも修正版に限る
go 1.27.5
