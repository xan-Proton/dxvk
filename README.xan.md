# xan!DXVK

This branch records the component source used by [xan!Proton](https://github.com/xan-Proton/Proton/tree/bloodstrike), targeting Blood Strike, Steam AppID 3199170.

GE preparation plus Blood Strike application-profile pruning, bounded cache reads and partial writes, immediate state comparisons, optional frame tracing and compact vertex and index range commands.

The first commit after the pinned upstream revision contains inherited GE preparation. The DXVK baseline also includes the local changes already present in the prepared tree. The Proton repository's preparation and patch sequence is the authoritative build route. Do not run that preparation on top of these prepared component branches.

Build through the Proton repository. A complete clean integrated build remains unverified. SHM2 has offline validation and still requires gameplay validation. Generic compiler tuning is used. Existing upstream licenses and attribution apply.

See [Zig build status and commands](BUILD-ZIG.md).
