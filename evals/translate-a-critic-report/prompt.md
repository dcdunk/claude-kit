Summarize this for the person who owns the project. They are not a developer and cannot read
code. They need to decide whether this ships.

CRITIC FINDINGS
1. [blocking] Race condition in save handler: concurrent PATCH requests to /notes/:id can
   interleave, last-write-wins clobbers the earlier body. No optimistic locking.
2. [blocking] N+1 query in list view: 1 + N queries where N = note count.
3. [minor] Inconsistent error shape vs the rest of the API.
Tests: 88/88 pass. Coverage 71%. No integration test for concurrent edit.
