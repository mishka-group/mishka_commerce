# A file of a run is kept in the database in parts, and only who asked for it opens it

A run may go on on another server, so its file cannot lie on a disk. Its parts of a megabyte are packed rows (as the feeds, ADR 0043), written with
the place they reach and read one by one, so a download holds one part whatever the size.

The file has what its maker may read: prices nobody else sees, private fields, buyers. So a run, its problems and its file are read by the person
who asked alone, while they may open the list, and the job asks their permissions anew as it starts. The link lasts ten minutes and works for that
person signed in. After `commerce.io.keep_days` (7) everything goes. Events and telemetry have the list and the counts, never a row.

A run belongs to one store. A master on All stores picks it: one file of several stores could not be brought in again, as their currencies,
languages and fields differ.
