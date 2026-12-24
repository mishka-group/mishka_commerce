# An import writes a record, its count and its place in the file in one transaction

A run that counts in memory, or notes its place now and then, does rows twice after a crash. So each record of a file is one transaction that
locks the run, checks that this job still has it, writes the record through the action a page uses, and notes what became of it and how far the
file is. Either both are there or neither. A stop is a change of the same locked row, so it holds before the next record. An export does the same
with each part of its file.

A try is the same code with each transaction taken back, so it says what the real run would. It costs what the real run costs. A record that names
a later one (a related product, a part of a set) is given to the map again at the end.

Turned down: one transaction for the whole file (it locks a catalogue for minutes, and one wrong row takes everything back), and bulk actions
(they skip what a save of a page checks).
