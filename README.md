# s01.governance

S01 governance pins and the policy asserted over them.

`LibSafeInvariants` pins the S01 governance Safe: its address per chain, owners, threshold and the creation initializer, and asserts a Safe against that policy via `rain-deploy`'s `LibSafe`.
