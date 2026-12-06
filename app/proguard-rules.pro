# HCC CALLGUARD - R8 / ProGuard rules.
# R8 stays disabled until Phase 14; these rules are the baseline.

-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod
-keepattributes SourceFile, LineNumberTable
-renamesourcefileattribute SourceFile

# Hilt, Room, WorkManager and Compose ship their own consumer rules.
# Components declared in AndroidManifest.xml are kept automatically by AGP.
# Phase 3+: add rules here only if release testing shows a need.
